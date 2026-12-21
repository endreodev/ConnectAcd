# ConnectACD

Cliente Telnet para Android, feito em Flutter, usado em coletores Zebra para operar as telas do **TOTVS Protheus (SIGAACD)**. Publicado no Google Play pela **IBYT Software Ltda.** (CNPJ 53.923.364/0001-00).

- **Pacote Android:** `com.ibyt.connect_acd`
- **Plataforma:** somente Android (`minSdk 24` / Android 7.0, `targetSdk 36` / Android 16)
- **Versão atual:** ver `version:` no [pubspec.yaml](pubspec.yaml)

Esta é a página única de documentação do projeto. O desenho técnico (arquitetura, decisões e regras) está no [Technical Design Document](docs/TDD.md).

## Sumário

1. [Funcionalidades](#1-funcionalidades)
2. [Estrutura do projeto](#2-estrutura-do-projeto)
3. [Desenvolvimento](#3-desenvolvimento)
4. [Build, assinatura e CI/CD](#4-build-assinatura-e-cicd)
   - [Fluxo de trabalho: issue → release → app DEV → aprovação → produção](#fluxo-de-trabalho-issue--release--app-dev--aprovação--produção)
5. [Publicação no Google Play](#5-publicação-no-google-play)
6. [Scanner Zebra (DataWedge): teste e diagnóstico](#6-scanner-zebra-datawedge-teste-e-diagnóstico)
7. [Compatibilidade Android](#7-compatibilidade-android)
8. [Solução de problemas](#8-solução-de-problemas)
9. [Histórico de versões](#9-histórico-de-versões)
10. [Contato](#10-contato)

---

## 1. Funcionalidades

- **Conexões Telnet salvas:** cadastro, edição e exclusão de conexões (nome, host, porta, usuário e senha opcionais), guardadas localmente em SQLite.
- **Terminal:** emulação VT100 com o pacote `xterm`, várias sessões simultâneas e indicador de status.
- **Compatível com o Protheus:** trata o protocolo Telnet (comandos IAC, inclusive o AYT que o servidor ADVPL envia várias vezes por segundo) e converte o texto em **Windows-1252** nos dois sentidos, para acentos e caracteres especiais funcionarem.
- **Login automático:** se a conexão tiver usuário e senha, o app envia os dois ao conectar.
- **Teclado próprio:** o teclado do sistema fica escondido; o terminal usa um teclado customizado com letras, números, símbolos, setas, Enter, Esc e Backspace.
- **Scanner Zebra:** leituras do DataWedge vão direto para o terminal. Leitores que funcionam como teclado também são detectados.
- **Tela sempre ligada** durante a sessão (wakelock).
- **Licença por código de ativação**, validada no servidor da IBYT só ao conectar (o app abre normalmente sem licença).
- **Sessão mantida em segundo plano:** ao minimizar ou apagar a tela, a sessão continua viva (serviço em primeiro plano com notificação "Sessão Protheus ativa", Wi-Fi ativo e CPU acordada) e o terminal volta de onde parou. O app também envia um sinal de vida discreto ao servidor quando fica parado. A sessão termina ao tocar em Sair.

## 2. Estrutura do projeto

```
lib/
├── main.dart                         # Entrada, tratamento global de erros, tema e ciclo de vida
├── models/telnet_connection.dart     # Modelo da conexão
├── providers/connection_provider.dart# CRUD das conexões (ChangeNotifier)
├── screens/
│   ├── splash_screen.dart            # Abertura; sincroniza a licença em paralelo (até ~1 s)
│   ├── home_screen.dart              # Lista de conexões; exige licença ao conectar
│   ├── add_connection_screen.dart    # Formulário de conexão
│   ├── terminal_screen.dart          # Terminal, teclado e leituras do scanner
│   ├── license_activation_screen.dart# Ativação por código
│   ├── about_screen.dart             # Sobre, contato e política de privacidade
│   └── datawedge_validation_screen.dart # Tela de diagnóstico do scanner (ver TDD, pendências)
├── services/
│   ├── telnet_service.dart           # Socket Telnet + TelnetProtocol (IAC e Windows-1252)
│   ├── connection_manager.dart       # Singleton com as sessões ativas
│   ├── database_service.dart         # SQLite (schema v3)
│   ├── license_service.dart          # Licenciamento
│   ├── socket_config.dart            # Opções de socket TCP
│   ├── wakelock_service.dart         # Tela sempre ligada
│   ├── permission_service.dart       # Permissões em tempo de execução
│   └── datawedge_test_service.dart   # Diagnóstico do scanner
└── widgets/                          # Teclado customizado, diálogo de sessões ativas, barra de título

android/app/src/main/kotlin/com/ibyt/connect_acd/MainActivity.kt  # Integração nativa com o DataWedge
test/                                 # Testes de licença e do protocolo Telnet
docs/TDD.md                           # Technical Design Document
.github/ISSUE_TEMPLATE/               # Formato padrão de issue (bug e melhoria)
.github/workflows/dev.yml             # App DEV (push na release)
.github/workflows/dart.yml            # Produção (push na main)
```

Principais dependências: `xterm`, `provider`, `sqflite`, `shared_preferences`, `http`, `uuid`, `wakelock_plus`, `permission_handler`, `url_launcher`, `flutter_datawedge`.

## 3. Desenvolvimento

Requisitos: Flutter estável (o CI usa **3.35.2**), Dart `^3.8.1` e **JDK 17**.

> O Gradle do projeto (Kotlin 2.1.0) **não funciona com JDK 25**: o build falha só com a mensagem da versão do Java (ex.: `25.0.3`). Use o JDK 17.

```bash
flutter pub get
flutter run                                   # debug no aparelho conectado
flutter analyze                               # lint (flutter_lints)
flutter test                                  # todos os testes
flutter test test/telnet_protocol_test.dart   # um arquivo
flutter build apk --release
flutter build appbundle --release             # AAB para o Google Play
flutter build apk --dart-define=IBYT_LICENSE_CODE=XXXX-XXXX   # código de licença embutido (opcional)
```

Convenções:
- Textos de tela, comentários e mensagens de commit em **português (pt-BR)**.
- Toda escrita no socket Telnet passa por `TelnetProtocol.encode` (Windows-1252). Nunca use `Socket.write`.
- Mudança de schema do banco exige subir `_databaseVersion` e criar o passo em `_onUpgrade`.

## 4. Build, assinatura e CI/CD

### Versionamento

`version:` no `pubspec.yaml` segue o formato `nome+build` (ex.: `1.6.9+120700000`). O `build` vira o `versionCode` do Android e **precisa ser maior a cada envio ao Google Play**. Nunca reutilize um `versionCode` já enviado.

### Branches

| Branch | Papel |
|---|---|
| `main` | **Produção.** Só recebe a `release` aprovada. Nunca recebe push direto. |
| `release` | **Homologação.** Junta as correções para teste e gera o app DEV. |
| `issue/<número>-<resumo>` | Trabalho de uma issue. Sai da `release` e volta para ela. |

### Fluxo de trabalho: issue → release → app DEV → aprovação → produção

Vale para **todo** pedido de mudança, inclusive quando quem implementa é o Claude (as regras detalhadas estão no [CLAUDE.md](CLAUDE.md)).

1. **Issue no GitHub** no formato padrão (`.github/ISSUE_TEMPLATE/bug.md` ou `melhoria.md`): problema, causa, solução, critérios de aceite e plano de testes. Uma issue por problema.
2. **Branch** `issue/<número>-<resumo>` criada a partir da `release`.
3. **Teste automatizado primeiro**: reproduz o bug (falha antes da correção) ou descreve o comportamento novo.
4. **Implementação**, `flutter analyze --no-fatal-infos` e `flutter test` verdes.
5. **Documentação** atualizada (`docs/TDD.md` e, se preciso, este README).
6. **Merge na `release`** → o CI gera o **app DEV** na pré-release [`dev`](https://github.com/endreodev/ConnectAcd/releases/tag/dev).
7. **APK de teste enviado ao responsável** (o mesmo app DEV, gerado localmente e entregue pelo WhatsApp quando o pedido veio por lá). Pode ser feito por um agente em segundo plano; o merge para produção só ocorre depois do aviso de aprovação.
8. **Teste no coletor** seguindo o plano da issue. O app DEV ("ConnectACD DEV", pacote `com.ibyt.connect_acd.dev`) instala **ao lado** do app de produção, com perfil próprio no DataWedge.
9. **Aprovação** do responsável. Reprovado: volta ao passo 2 com nova branch.
10. **Produção**: sobe a versão no `pubspec.yaml`, PR/merge `release` → `main`, o CI gera a release `v<versão>`, as issues são fechadas e o AAB vai para o Google Play (seção 5).

### Pipelines

**App DEV, `.github/workflows/dev.yml`** (todo push na `release`): JDK 17 + Flutter 3.35.2 → `flutter analyze --no-fatal-infos` → `flutter test` → APK com `CONNECTACD_DEV_BUILD=true` → recria a pré-release `dev` com o arquivo `ConnectACD-DEV-<versão>-<commit>.apk`.

**Produção, `.github/workflows/dart.yml`** (push e pull request para a `main`):

1. **build-android** (ubuntu, environment `app`): JDK 17 + Flutter 3.35.2, análise e testes, keystore a partir dos secrets, APK e AAB, artefatos com APK, AAB e `mapping.txt`.
2. **release** (só em push na `main`): apaga e recria a release e a tag `v<versão>` com APK, AAB e `mapping.txt`.

> Se a `main` receber push sem subir a versão, a release daquela versão é **sobrescrita**.

O que muda no app DEV (`android/app/build.gradle.kts`, ativado por `CONNECTACD_DEV_BUILD=true`):

| | Produção | DEV |
|---|---|---|
| Pacote | `com.ibyt.connect_acd` | `com.ibyt.connect_acd.dev` |
| Nome no aparelho | ConnectACD | ConnectACD DEV |
| Versão | `1.7.4` | `1.7.4-dev` |
| Perfil DataWedge | `ConnectAcdProfile` | `ConnectAcdDevProfile` |
| Ação do scan | `com.ibyt.connect_acd.SCAN` | `com.ibyt.connect_acd.dev.SCAN` |

### Assinatura de produção

O `android/app/build.gradle.kts` lê `android/key.properties` ou, na falta dele, as variáveis `KEY_ALIAS`, `KEY_PASSWORD`, `STORE_PASSWORD` e `KEYSTORE_FILE`. Sem essas informações, o release sai com **assinatura debug**, e o Google Play rejeita.

No CI, os secrets ficam no **environment `app`** do GitHub (Settings → Environments → app):

| Secret | Conteúdo |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Keystore (`.jks`) em base64 |
| `ANDROID_KEYSTORE_PASSWORD` | Senha do keystore |
| `ANDROID_KEY_PASSWORD` | Senha da chave |
| `ANDROID_KEY_ALIAS` | Alias da chave |

O workflow grava o keystore em `android/app/upload-keystore.jks` e cria o `android/key.properties`. Nos logs do build deve aparecer `✅ Production keystore configured, using RELEASE SIGNING`.

Build assinado local: crie `android/key.properties` (modelo em `android/key.properties.example`):

```properties
storePassword=SENHA_DO_KEYSTORE
keyPassword=SENHA_DA_CHAVE
keyAlias=ALIAS
storeFile=upload-keystore.jks   # caminho relativo a android/app/
```

`key.properties` e `*.jks` estão no `.gitignore`. **Nunca commite o keystore nem senhas.** Guarde backup do keystore: sem ele não é possível atualizar o app no Google Play.

Para converter o keystore em base64: `base64 -i upload-keystore.jks | pbcopy` (macOS) ou `base64 -w 0 upload-keystore.jks` (Linux).

### R8/ProGuard e arquivo de mapping

O release usa R8 (minify, shrink e ofuscação) com as regras de `android/app/proguard-rules.pro`. O `mapping.txt` sai em `build/app/outputs/mapping/release/` e vai junto em cada release do GitHub. Envie-o ao Google Play Console (App Bundle Explorer → a versão → Downloads → arquivo de desofuscação) para ver os crashes com nomes reais.

### App Bundle

Configuração em `build.gradle.kts`: divisão por densidade e ABI ligada; por idioma e textura desligada. ABIs: `armeabi-v7a`, `arm64-v8a`, `x86_64`.

## 5. Publicação no Google Play

1. Suba a versão no `pubspec.yaml` (o número depois do `+` tem que crescer).
2. Faça push na `main` e espere o CI terminar.
3. Baixe o `app-release.aab` e o `mapping.txt` da release em https://github.com/endreodev/ConnectAcd/releases.
4. No Play Console: Versões → Produção → criar versão → enviar o AAB → notas da versão.
5. Envie o `mapping.txt` da mesma versão.

**URLs exigidas pelo Play Console** (devem abrir sem login, com HTTPS, em página web comum):

| Campo | URL |
|---|---|
| Política de privacidade | https://ibyt.com.br/connectacd/privacy_policy.html |
| Termos de serviço | https://ibyt.com.br/connectacd/privacy_policy.html (hoje usa a mesma página) |

As páginas ficam no repositório do site (`ibyt.com.br`, pasta `connectacd/`), publicado na Hostinger.

**Segurança dos dados (Play Console):** a declaração precisa bater com a política de privacidade. O app guarda as conexões só no aparelho. Ao conectar, envia ao servidor de licenças da IBYT o código de ativação, um identificador gerado para o aparelho e a plataforma. Não coleta o conteúdo das sessões de terminal, não tem anúncios e não é destinado a crianças.

Erros comuns do Play Console:
- **"Não permite que os usuários existentes façam a atualização"**: o `versionCode` não foi aumentado.
- **"Não adiciona nem remove pacotes de apps"**: confira a configuração de `bundle {}` descrita acima.
- **AAB rejeitado por assinatura debug**: faltam os secrets do keystore (seção 4).

## 6. Scanner Zebra (DataWedge): teste e diagnóstico

Como funciona: ao abrir, o `MainActivity` cria e configura o perfil **ConnectAcdProfile** no DataWedge (saída por intent em broadcast com a ação `com.ibyt.connect_acd.SCAN`, saída por teclado desligada; no app DEV, `ConnectAcdDevProfile` e `com.ibyt.connect_acd.dev.SCAN`) e repassa cada leitura ao Flutter pelo canal `com.symbol.datawedge.api`.

Teste no aparelho:

```bash
adb devices
flutter run --release
adb logcat -c
adb logcat | grep -E "DATAWEDGE|DataWedge|flutter"
```

Ao escanear, o log nativo deve mostrar `Broadcast received - Action: com.ibyt.connect_acd.SCAN` e `Sending to Flutter - Barcode: '...'`.

Simular uma leitura sem o scanner:

```bash
adb shell am broadcast -a com.ibyt.connect_acd.SCAN --es com.symbol.datawedge.data_string "TESTE123"
```

No app DEV, use a ação `com.ibyt.connect_acd.dev.SCAN`. Se `TESTE123` aparecer no terminal, o app está certo e o problema está na configuração do DataWedge.

Se a leitura não chega:
1. Teste o scanner em outro app (Notas, por exemplo). Se não funcionar lá, o problema é o scanner ou o DataWedge.
2. No app **DataWedge**, abra o perfil **ConnectAcdProfile** e confira: perfil ativo; app associado `com.ibyt.connect_acd`; Barcode Input ligado; Intent Output ligado com a ação `com.ibyt.connect_acd.SCAN` e entrega por Broadcast; Keystroke Output desligado.
3. Se estiver errado, apague o perfil, feche o ConnectACD e abra de novo: o perfil é recriado.

Para suporte, envie: modelo do aparelho, versão do Android, versão do DataWedge, log filtrado (`adb logcat | grep -E "DATAWEDGE|DataWedge|flutter" > logs.txt`) e print do perfil.

## 7. Compatibilidade Android

| Android | API | Observação |
|---|---|---|
| 7.0 | 24 | Versão mínima |
| 9 | 28 | Última versão em que as permissões de armazenamento valem (`maxSdkVersion=28`) |
| 10 | 29 | `requestLegacyExternalStorage` ligado |
| 11 a 16 | 30–36 | Scoped Storage; `targetSdk` e `compileSdk` 36 |

Permissões: Internet, estado de rede e Wi-Fi, wake lock, `com.symbol.datawedge.permission.RMD` e armazenamento só até o Android 9. O tráfego sem criptografia está liberado (`usesCleartextTraffic` e `network_security_config.xml`) porque Telnet não usa TLS.

Aparelhos de referência: Zebra TC21/TC26 (Android 10+) e TC52/TC57 (Android 11+).

### Modo diagnóstico (comando do painel)

O app pergunta ao painel a cada 60 s (POST em `device-log.php` com `"heartbeat": true` e `"logs": []`) e lê o campo `diagnostic` de toda resposta 200: `true` ou `{"enabled": true, "minutes": 30}` (padrão 30, máximo 60). Ligado, o app envia nível debug (inclui `rx`/`tx` do Telnet: tamanho e teclas de controle, nunca o que foi digitado) a cada 5 s e volta ao normal sozinho ao fim do prazo. Um comando não religa depois de expirar: o painel precisa parar de mandar `diagnostic` (ou mandar `false`) para rearmar. Para o painel: aceitar heartbeat com `logs` vazio, responder `{"ok": true, "diagnostic": ...}` e exibir os logs ao vivo.

### Logs do aplicativo (`AppLog`)

Os logs de cada aparelho são enviados ao painel da IBYT (**ibyt.com.br/admin → Licenças → Aparelhos → Logs**) para diagnóstico em campo.

**Como usar** (`lib/services/app_log.dart`):

```dart
AppLog.i(LogTag.telnet, 'Conexão estabelecida', context: {'host': host});
AppLog.e(LogTag.api, 'Falha na chamada', context: {'http': 500}, error: e, stackTrace: st);
```

Níveis: `d` (debug, só local), `i`, `w`, `e` e `f` (fatal). Erros não tratados do Flutter e crashes nativos são registrados como `fatal` e enviados na abertura seguinte.

**Tags padrão:** `boot`, `licenca`, `api`, `telnet`, `ui`, `scanner`, `banco`, `crash` (`LogTag`).

**Funcionamento:** fila local persistida (máx. 500 itens; `error` e `fatal` são os últimos a serem descartados), enviada em lotes de até 100 itens / 512 KB a cada 60 s, ao ir para segundo plano, 5 s após um `error`/`fatal` e após a validação da licença. Nada é enviado antes de o aparelho ter código de ativação e `device_uid` validados. Falha de envio nunca trava o app (backoff de 30 s a 15 min).

**É PROIBIDO logar** (LGPD): senha, token, `api_key`, código de ativação, cookies, cabeçalhos de autenticação, CPF/CNPJ, e-mail, telefone, endereço, nome de clientes, conteúdo de mensagens, fotos ou arquivos, e corpo inteiro de requisição ou resposta (só método, rota, status e duração). O `LogMasker` troca por `***` o que reconhece, mas ele é a última barreira, não a primeira.

**Baixar o log do aparelho:** menu ⋮ da tela inicial ou tela *Sobre* → *Baixar log do aparelho*. Grava o arquivo em `Downloads` e, em seguida, apaga o log local para não acumular.

**Testar manualmente:** gerar um log de cada nível, desligar a internet, religar e conferir no painel que chegaram sem duplicar (o servidor deduplica por `event_id`).

## 8. Solução de problemas

| Sintoma | Causa e solução |
|---|---|
| Build falha só com a versão do Java (ex.: `25.0.5.1`) | JDK 25 em uso. Use o JDK 17 (no CI já está fixado). |
| Terminal em branco ou caracteres estranhos no Protheus | Texto não tratado como Windows-1252 ou comandos IAC misturados ao texto. Já corrigido na 1.6.9; mantenha toda escrita via `TelnetProtocol.encode`. |
| Sessão cai ao minimizar | Não deveria: o serviço em primeiro plano mantém a sessão. Confira se a notificação "Sessão Protheus ativa" aparece, se a economia de bateria do aparelho não está matando o app e se o Wi-Fi não está em modo de economia. |
| "Licença inválida" ao conectar | Veja o status retornado pelo servidor: `pending` (aprovar o aparelho no admin), `device_limit`, `blocked`, `suspended`, `expired` ou código inválido. |
| Scanner não envia leitura | Seção 6. |
| Build do iOS ou de outra plataforma | O projeto é somente Android; as pastas de outras plataformas foram removidas. |

## 9. Histórico de versões

| Versão | Principais mudanças |
|---|---|
| 1.7.4 | Ao abrir o app, pede ao Android a isenção da otimização de bateria (diálogo do sistema; se recusado, pergunta de novo só após 7 dias) (#18). |
| 1.7.3 | Modo diagnóstico ativado pelo painel da IBYT: envia tudo (inclusive debug e tráfego Telnet) a cada 5 s por 30 min e volta ao normal sozinho (#16). |
| 1.7.2 | O log "Conexão perdida" passa a trazer o rastro do tráfego (últimos eventos enviados/recebidos, bytes e tempo desde o último dado) para diagnosticar quedas (#14). |
| 1.7.1 | Erro de escrita em conexão derrubada deixa de aparecer como fatal falso nos logs; passa a ser tratado como queda de conexão (#12). |
| 1.7.0 | Logs remotos para o painel da IBYT e botão "Baixar log do aparelho" (#10); correção de toque duplo que gerava tela de erro (#8). |
| 1.6.10 | Detecção de queda com aviso "Conexão perdida" (#5), sessão mantida em segundo plano (#7), TCP keep-alive ativo no Android (#2); link da Política de Privacidade e Termos corrigido (#3); fluxo com branch `release` e app DEV (#4). |
| 1.6.9 | Protocolo Telnet (IAC) e Windows-1252 para o Protheus; CI com JDK 17; projeto passa a ser somente Android. |
| 1.6.8 | Licença por código de ativação validada no servidor. |
| 1.6.7 | `targetSdk 36` (Android 16), vigência da licença e aviso de renovação. |
| 1.5.5 | `minSdk 24`; permissões de armazenamento restritas ao Android 9; remoção de permissões não usadas. |
| 1.5.1 | Tratamento global de erros (`runZonedGuarded`, `FlutterError.onError`, `PlatformDispatcher.onError`, `ErrorWidget` discreto), navegação protegida com `mounted` e recriação automática do banco corrompido. |
| 1.5.0 | Tema verde/amarelo, página Sobre com links funcionais, splash mais rápido. |
| 1.4.x | R8/ProGuard com mapping, nomes padrão dos artefatos, correções do App Bundle e do versionamento para o Google Play. |
| 1.3.0 | Atualização de dependências, integração com DataWedge, gerenciamento de permissões e licença. |
| 1.2.0 | Primeira versão: cliente Telnet com xterm, múltiplas conexões, SQLite e Material 3. |

## 10. Contato

**IBYT Software Ltda.**: contato@ibyt.com.br · (65) 98171-9837 · https://ibyt.com.br
