# ConnectACD: Technical Design Document

| | |
|---|---|
| **Produto** | ConnectACD, cliente Telnet Android para coletores Zebra |
| **Versão do app** | 1.6.10 (build 120800000) |
| **Atualizado em** | 14/12/2026 |
| **Responsável** | IBYT Software Ltda. |

Documento de referência técnica: o que o sistema faz, como está construído, por que as decisões foram tomadas e quais regras não podem ser quebradas. Para instalação, build e publicação, veja o [README](../README.md).

---

## 1. Contexto e objetivo

Operadores de armazém usam coletores Zebra para trabalhar nas telas do **TOTVS Protheus, módulo SIGAACD** (Automação e Coleta de Dados). Essas telas são servidas por um servidor ADVPL via **Telnet**. O ConnectACD é o terminal que roda no coletor: conecta ao servidor, mostra a tela, envia o que o operador digita e injeta as leituras do scanner.

### Objetivos
- Mostrar as telas do Protheus corretamente, com acentuação.
- Integrar o scanner Zebra (DataWedge) sem passos manuais de configuração.
- Ser estável em uso contínuo: não fechar por erro, tela sempre ligada durante a sessão.
- Controlar o uso por licença comercial, sem bloquear a abertura do app.

### Fora do escopo
- SSH, TLS ou qualquer criptografia de transporte (Telnet é texto puro, como o Protheus exige).
- Plataformas além do Android (iOS, web e desktop foram removidos na 1.6.9).
- Gravação ou envio do conteúdo das sessões.

## 2. Visão geral da arquitetura

```
┌──────────────────────────── App Flutter (Dart) ────────────────────────────┐
│                                                                            │
│  SplashScreen ──► HomeScreen ──(conectar)──► TerminalScreen                │
│                     │   ▲                       │    ▲     ▲               │
│        _ensureLicensed  │                       │    │     │ leituras      │
│                     ▼   │                       ▼    │     │               │
│        LicenseActivationScreen         TelnetService │  MethodChannel      │
│                     │                  + TelnetProtocol  "com.symbol.      │
│                     ▼                       │          datawedge.api"      │
│              LicenseService                 │                ▲             │
│                     │      ConnectionProvider ─► DatabaseService (SQLite)  │
│                     │      ConnectionManager (sessões ativas, singleton)   │
└─────────────────────┼───────────────────────┼────────────────┼─────────────┘
                      │ HTTPS                 │ TCP (Telnet)   │ broadcast
                      ▼                       ▼                │
        ibyt.com.br/api/license.php   Servidor ADVPL/Protheus  MainActivity.kt
                                                              ◄── DataWedge (Zebra)
```

| Camada | Componentes | Responsabilidade |
|---|---|---|
| Telas | `screens/*` | Navegação e interação |
| Estado | `ConnectionProvider`, `ConnectionManager` (`provider` + `ChangeNotifier`) | Conexões salvas e sessões ativas |
| Serviços | `TelnetService`, `LicenseService`, `DatabaseService`, `SocketConfig`, `WakelockService` | Rede, licença, persistência |
| Nativo | `MainActivity.kt` | DataWedge e permissões |
| Externo | Servidor de licenças IBYT, servidor Protheus, DataWedge | |

## 3. Fluxos principais

### 3.1 Abertura do app
1. `main()` configura o tratamento global de erros (seção 8) e roda o app dentro de `runZonedGuarded`.
2. `SplashScreen` chama `LicenseService.syncValidity()` em paralelo e espera **no máximo ~1 s**, depois troca para `HomeScreen`.
3. A licença **não** é exigida na abertura: sem licença o app abre normalmente.

### 3.2 Conectar a um servidor
1. O usuário toca numa conexão na `HomeScreen`, que chama `_ensureLicensed()`:
   - Licença válida no cache: segue.
   - Há código salvo mas a licença não é válida: consulta o servidor (`syncValidity`) com um indicador de carregamento.
   - Continua inválida: abre `LicenseActivationScreen`. Só segue se a ativação der certo.
2. Atualiza `lastConnected` e abre a `TerminalScreen`.
3. `TelnetService.connect()` valida host e porta, abre o socket (timeout de **10 s**), aplica as opções de socket e cria o `TelnetProtocol`. Opções de socket (`SocketConfig`): `tcpNoDelay`, buffers de 64 KB e **TCP keep-alive** com primeira sonda após 300 s parado, sondas a cada 60 s e conexão dada como morta após 3 sondas sem resposta. No Android são usadas as opções do Linux (`SocketConfig.keepAliveOptions`, issue #2).
4. Se houver usuário, envia `usuario\r\n`. Se houver senha, espera **500 ms** e envia `senha\r\n`. Os dois passam por `TelnetProtocol.encode`.
5. **Detecção de queda (issue #5).** O `TelnetService` é o único a escutar o socket e tem um *watchdog*: se **nenhum byte** chegar do servidor por **15 s** (`inactivityTimeout`), a conexão é dada como morta. O Protheus manda `IAC AYT` várias vezes por segundo, então o silêncio indica conexão meio-aberta (ex.: queda de Wi-Fi), que o TCP demora minutos para notar. Qualquer byte recebido (mesmo só comandos IAC, que não geram texto) reinicia o relógio. Servidor que fecha, erro de socket e falha de envio têm o mesmo tratamento. O serviço destrói o socket e emite **uma única vez** em `onConnectionLost`; `disconnect()` manual não emite.
6. Ao receber a queda, a `TerminalScreen` escreve `[Conexão perdida]`, remove a sessão do `ConnectionManager`, esconde o teclado próprio e mostra a faixa vermelha **"Conexão perdida"** com o botão **Reconectar**. O botão descarta o serviço antigo, limpa o terminal e conecta de novo (volta ao login do Protheus; a sessão antiga se perde).
7. Escrever numa conexão já derrubada não lança na hora: o erro sai assíncrono por `socket.done`. O `TelnetService` escuta `socket.done` e trata o erro como queda (motivo "erro de escrita"), notificada uma única vez. Se algum `SocketException` ainda escapar, `AppLog.classifyUncaught` o registra como aviso na tag `telnet` (com `errno`, endereço e porta), não como fatal. Erro sem pilha (nascido no nativo) leva `tipo` e `stack_indisponivel` no contexto (issue #12).
8. Todo log de queda leva o rastro do `TrafficTrace`: últimos 20 eventos rx/tx, totais e segundos desde o último rx/tx. No envio nunca vai o que foi digitado (só tamanho e teclas de controle); no recebimento vai um trecho curto da tela, mascarado pelo `LogMasker` (#14).

### 3.3 App vai para segundo plano
Minimizar **não derruba mais a sessão** (issue #7). Ao abrir a primeira sessão, o `ConnectionManager` liga o `KeepAliveService`, um serviço em primeiro plano do Android (`ConnectionKeepAliveService`, notificação "Sessão Protheus ativa") que segura um `WifiLock` (Wi-Fi ativo) e um `WakeLock` parcial (CPU acordada com a tela apagada). Ele para quando a última sessão fecha, e também se o app for removido dos recentes. O terminal volta exatamente como estava, sem limpar a tela. A sessão termina ao sair da tela do terminal (Sair), por queda real de conexão (seção 3.2, item 5) ou se o sistema destruir o processo.

**Sinal de vida:** se o app ficar 25 s sem enviar nada, o `TelnetService` manda `IAC NOP` (`keepAliveInterval`), que não altera a tela. Qualquer escrita real reinicia a contagem. Pode ser desligado com `Duration.zero` se o Protheus reagir mal.

## 4. Protocolo Telnet e codificação

Implementado em `lib/services/telnet_service.dart`, testado em `test/telnet_protocol_test.dart`.

### 4.1 Problema
O servidor ADVPL envia o comando **IAC AYT** (`ff f6`) várias vezes por segundo e usa **Windows-1252**. A versão antiga decodificava cada pacote como UTF-8 e descartava o pacote inteiro quando a decodificação falhava, deixando o terminal em branco.

### 4.2 Desenho: `TelnetProtocol`
Parser com estado (máquina de estados `_stData`, `_stIac`, `_stOption`, `_stSb`, `_stSbIac`) que:
- **Separa comandos de texto**, mesmo quando um comando IAC chega partido entre dois pacotes.
- **Negocia opções uma vez por opção** (guarda o que já respondeu para não entrar em laço):
  - Aceita do servidor: `ECHO` (1) e `SUPPRESS-GO-AHEAD` (3).
  - Oferece: `SUPPRESS-GO-AHEAD` e `TERMINAL-TYPE` (24), respondendo `VT100`.
  - Recusa o resto (`DONT`/`WONT`).
- Trata `IAC IAC` como o byte 255 literal.
- **Decodifica Windows-1252**: a faixa `0x80–0x9F` usa a tabela `_cp1252High`; o resto coincide com Latin-1. Nunca descarta texto.
- **Codifica Windows-1252** na saída: caracteres sem representação viram `?`, e o byte 255 (`ÿ`) é dobrado (`IAC IAC`).

### 4.3 Regra
**Toda escrita no socket passa por `TelnetProtocol.encode`**, inclusive usuário e senha. `Socket.write` envia UTF-8 e quebra acentos e o byte 255.

## 5. Terminal e entrada de dados

- **Renderização:** pacote `xterm` (`Terminal` + `TerminalView`).
- **Teclado:** o teclado do sistema fica escondido de propósito (`TextInput.hide`) e o foco é recuperado sempre. A entrada é pelo `widgets/custom_keyboard.dart` (letras, números, símbolos, setas, Enter, Esc, Backspace). A altura do teclado diminui em paisagem.
- **Tela ligada:** `WakelockService` mantém a tela acesa durante a sessão.
- **Várias sessões:** `ConnectionManager` (singleton) mantém um `TelnetService` por conexão; o `active_connections_dialog` lista as sessões abertas e permite desconectar uma ou todas.

## 6. Scanner Zebra (DataWedge)

### 6.1 Lado nativo (`MainActivity.kt`)
Na abertura:
1. Habilita o DataWedge e desativa o `Profile0`.
2. Cria e configura o perfil associado ao próprio pacote (`packageName`):
   - Nome do perfil: **`ConnectAcdProfile`** em produção, **`ConnectAcdDevProfile`** no app DEV.
   - Barcode Input ligado.
   - Intent Output ligado: ação **`<pacote>.SCAN`** (`com.ibyt.connect_acd.SCAN` em produção, `com.ibyt.connect_acd.dev.SCAN` no DEV), entrega por broadcast, dados em `com.symbol.datawedge.data_string` e tipo em `com.symbol.datawedge.label_type`.
   - Keystroke Output desligado (evita a leitura chegar em dobro).
3. Troca para esse perfil e registra um `BroadcastReceiver` para `<pacote>.SCAN`, `...api.NOTIFICATION_ACTION` e `...api.RESULT_ACTION`.
4. Cada leitura vai para o Flutter pelo `MethodChannel` **`com.symbol.datawedge.api`**.

O manifesto declara a ação como `${applicationId}.SCAN`. Nada no código nativo pode fixar o pacote: o app DEV e o de produção convivem no mesmo coletor e não podem disputar perfil nem ação (issue #4).

### 6.2 Lado Flutter (`TerminalScreen`)
- Escuta o mesmo canal e envia o código lido ao servidor.
- Também detecta **leitores no modo teclado**: teclas que chegam com menos de **80 ms** de intervalo entram num buffer, que é enviado após **300 ms** sem novas teclas.

## 7. Licenciamento

Implementado em `lib/services/license_service.dart` (classe estática), testado em `test/license_service_test.dart`.

### 7.1 Protocolo com o servidor
`POST https://ibyt.com.br/api/license.php` (JSON, timeout de 6 s):

```json
{ "api_key": "<chave fixa do app>", "code": "XXXX-XXXX", "device_uid": "<uuid v4>", "platform": "android" }
```

Campos usados da resposta: `licensed` (bool, obrigatório), `status`, `client`, `contracted_at`, `expires_at`, `message`.

Status conhecidos: `valid`, `no_expiry`, `pending` (aparelho aguardando aprovação), `device_limit`, `blocked`, `suspended`, `expired`, `invalid_code`, `code_mismatch`, `invalid_key`, `missing_key`, `app_inactive`.

### 7.2 Cache local (SharedPreferences)
`license_code`, `license_start_date`, `license_expiration_date`, `license_no_expiry`, `license_server_licensed`, `license_server_status`, `license_device_uid` (UUID gerado uma vez por instalação).

### 7.3 Regras de projeto (não quebrar)
1. `isLicenseValid()` usa **só o cache**: código ativado, `licensed = true` na última resposta e vigência não vencida.
2. O servidor só é consultado quando a licença em cache é inválida ou faltam **10 dias ou menos** para vencer (`serverCheckDays`).
3. Respostas 5xx, respostas malformadas e erros de rede **nunca apagam** uma licença salva.
4. Código digitado errado em `activate()` **não sobrescreve** uma licença válida já salva.
5. Resposta sem `client` significa código não encontrado.
6. Resposta sem datas (ex.: aparelho `pending`) **não altera** a vigência salva.
7. O aviso de renovação aparece nos últimos **30 dias** (`renewalWarningDays`).
8. A `api_key` é fixa no código e não deve virar configuração.
9. Um código pode ser embutido no build com `--dart-define=IBYT_LICENSE_CODE=XXXX-XXXX`.

### 7.4 Testabilidade
Os testes injetam `LicenseService.httpClient` (`MockClient`) e `LicenseService.clock`, e chamam `resetForTesting()` e `SharedPreferences.setMockInitialValues` entre os casos.

## 8. Persistência

- **Banco:** `telnet_connections.db` (sqflite), `_databaseVersion = 3`.
- **Tabela de conexões:** `id TEXT PK`, `name`, `host`, `port`, `connectionType` (padrão `'ssh'`, legado), `username`, `password`, `privateKey`, `usePrivateKey`, `createdAt`, `lastConnected`. Usuário e senha aceitam vazio (Telnet sem login).
- **Migração:** toda mudança de schema sobe `_databaseVersion` e ganha um passo em `_onUpgrade`, que recria a tabela por uma cópia `*_new` preservando os dados.
- **Recuperação:** se a abertura do banco falhar, o banco é apagado e recriado; a inicialização do SharedPreferences tenta de novo após 100 ms.
- As senhas das conexões ficam no SQLite do app, sem criptografia própria (protegidas pelo sandbox do Android).

## 9. Tratamento de erros e estabilidade

Introduzido na 1.5.1 depois de crashes em produção ("app has a bug"):
- `runZonedGuarded` envolvendo o app.
- `FlutterError.onError`: mostra o erro em debug; em release só registra no log.
- `PlatformDispatcher.instance.onError`: retorna `true` (erro tratado) em release.
- `ErrorWidget.builder`: em release, um ícone discreto no lugar da tela vermelha.
- Navegações checam `mounted` antes e depois de operações assíncronas.

Efeito colateral aceito: em release, erros não tratados não derrubam o app, mas também não aparecem para o usuário. Não há serviço de relatório de crashes; o Play Console (com o `mapping.txt`) é a fonte.

### 9.1 Logs remotos (issue #10)
`AppLog` (`lib/services/app_log.dart`) mascara (`LogMasker`), grava no log local (`app_log.txt`, até ~1 MB) e enfileira em `LogQueue` (`log_queue.json`, 500 itens). `LogUploader` envia para `POST https://ibyt.com.br/api/device-log.php` com as mesmas credenciais da licença (`LicenseService.logCredentials`). Crash nativo: `MainActivity` grava `native_crash.json` no handler de exceções e o app o registra como `fatal` na abertura seguinte. O canal `com.ibyt.connect_acd/logs` também grava o log baixado em `Downloads`. Nível mínimo remoto: `info` (`AppLog.minRemoteLevel`).

## 10. Build, distribuição e segurança

- **Plataforma:** Android, `minSdk 24`, `targetSdk`/`compileSdk 36`, Java/Kotlin target 11, NDK 27, ABIs `armeabi-v7a`, `arm64-v8a`, `x86_64`.
- **Ferramentas:** Gradle 8.12, AGP 8.9.1, Kotlin 2.1.0. **Exige JDK 17** (JDK 25 quebra o build).
- **Release:** R8 com minify, shrink e ofuscação; `mapping.txt` publicado em cada release.
- **Assinatura:** `android/key.properties` ou variáveis de ambiente; sem elas, cai em assinatura debug (rejeitada pelo Play).
- **Ambientes e CI/CD (GitHub Actions):**
  - `release` → `dev.yml`: análise, testes e **app DEV** (`CONNECTACD_DEV_BUILD=true`: pacote `com.ibyt.connect_acd.dev`, nome "ConnectACD DEV", versão `-dev`) na pré-release `dev`.
  - `main` → `dart.yml`: análise, testes, APK, AAB e mapping; recria a release `v<versão>`.
  - Fluxo completo (issue → `issue/<n>` → `release` → app DEV → aprovação → `main`) no README, seção 4, e regras no `CLAUDE.md`.
- **Rede:** cleartext liberado (Telnet). A comunicação de licença é HTTPS.
- **Privacidade:** o conteúdo das sessões nunca sai do aparelho; o servidor de licenças recebe só código, UUID do aparelho e plataforma.
- **Links legais no app:** Política de Privacidade e Termos de Uso (tela Sobre) usam a constante `AboutScreen.privacyPolicyUrl` = `https://ibyt.com.br/connectacd/privacy_policy.html`, a mesma URL cadastrada no Google Play Console (issue #3).

## 11. Testes

| Arquivo | Cobre |
|---|---|
| `test/about_screen_test.dart` | URL da política de privacidade/termos e ausência da URL antiga (404) |
| `test/socket_config_test.dart` | Opções de keep-alive por sistema (Android usa as do Linux) |
| `test/action_guard_test.dart` | `ActionGuard`: ignora chamada repetida durante a execução e o cooldown, libera depois e após erro |
| `test/log_masker_test.dart` | Máscara LGPD (e-mail, CPF/CNPJ, telefone, cartão, Bearer/JWT, chaves sensíveis, código de ativação) e casos que não devem ser mascarados |
| `test/log_queue_test.dart` | Fila de logs: limite de 500, prioridade de error/fatal, persistência em arquivo |
| `test/log_uploader_test.dart` | Envio de logs: 200, 429, 413, backoff, sem licença, blocked, invalid_key, lote de 100 itens / 512 KB, um envio por vez |
| `test/telnet_service_test.dart` | Detecção de queda: silêncio, servidor que fecha (notifica uma vez), IAC contínuo mantém viva, `disconnect` manual não notifica; sinal de vida `IAC NOP` após ociosidade, reiniciado por escrita e parado no `disconnect` |
| `test/telnet_protocol_test.dart` | Separação de IAC (inclusive partido entre pacotes), negociação de opções, `IAC IAC`, Windows-1252 nos dois sentidos |
| `test/license_service_test.dart` | Regras da seção 7.3 com servidor e relógio simulados |

Rodar: `flutter test`. Testes manuais do scanner estão no [README, seção 6](../README.md#6-scanner-zebra-datawedge-teste-e-diagnóstico).

Lacunas: não há testes de integração nem de `DatabaseService`, `ConnectionManager` e `TerminalScreen`.

## 12. Pendências e riscos conhecidos

| # | Item | Impacto | Onde |
|---|---|---|---|
| 1 | `DataWedgeTestService` / `DataWedgeValidationScreen` usam o canal `com.ibyt.connect_acd/scanner`, que o `MainActivity` não registra. As chamadas falham em silêncio. | Tela de diagnóstico não funciona. | `lib/services/datawedge_test_service.dart` |
| 2 | `SocketConfig.connectionTimeout` (30 s) não é usado; o timeout real de conexão é 10 s, fixo no `TelnetService`. | Confusão na manutenção. | `socket_config.dart`, `telnet_service.dart` |
| 3 | Código e esquema legados de SSH (`connectionType`, `privateKey`, `usePrivateKey`) e caminho de SharedPreferences para web no `DatabaseService`. | Código morto. | `database_service.dart` |
| 5 | Ao tocar no terminal o teclado nativo do Android às vezes abre junto com o teclado próprio (visto em vídeo de campo, issue #5). Não alterado por risco no foco/DataWedge. | Teclado duplicado na tela. | `terminal_screen.dart` |
| 4 | O keystore de produção em base64 já esteve commitado num `.md` (removido na reorganização da documentação, mas continua no histórico do git). | Exposição do keystore (protegido por senha). | Histórico do git |

## 13. Decisões registradas

| Decisão | Motivo |
|---|---|
| Manter a sessão viva ao minimizar, com serviço em primeiro plano (issue #7; substitui "encerrar todas as sessões ao minimizar") | Reconectar volta ao início do Protheus e o operador perde onde estava; a queda de Wi-Fi/CPU em segundo plano era a causa provável das travas. Custo: mais bateria durante a sessão. |
| Licença verificada só ao conectar | O app abre sempre, mesmo sem internet ou com o servidor de licenças fora do ar. |
| Consultar o servidor só perto do vencimento | Reduz dependência de rede; o cache vale até 10 dias antes de vencer. |
| Falha do servidor não invalida licença | Instabilidade da IBYT não pode parar a operação do cliente. |
| Teclado próprio no lugar do teclado do sistema | Mantém o foco no terminal para as leituras do scanner e dá acesso direto a setas e Esc, usados nas telas do Protheus. |
| Perfil do DataWedge criado pelo app | Elimina configuração manual em cada coletor. |
| Watchdog de 15 s sem bytes para dar a conexão por perdida (issue #5) | O keep-alive do TCP leva minutos; o AYT do Protheus chega várias vezes por segundo, então 15 s de silêncio já é queda de verdade. |
| Navegação protegida por `ActionGuard` (issue #8) | Toque duplo empilhava duas telas durante a animação e gerava o erro `RenderFractionalTranslation not laid out`; também abria duas sessões Telnet da mesma conexão. |
| Logs remotos com fila persistida e máscara obrigatória (issue #10) | Diagnosticar quedas e travas em campo sem depender de foto/vídeo; a máscara antes de enfileirar atende à LGPD. O log local baixado é apagado em seguida para não acumular. |
| Somente Android | Os coletores Zebra são Android; manter outras plataformas só custava build e manutenção. |
| JDK 17 fixado no CI | O runner passou a usar JDK 25, incompatível com o Kotlin 2.1.0 do projeto. |
| Homologação pela branch `release` com app DEV (issue #4) | Nada vai para produção sem teste no coletor e aprovação do responsável. |
| App DEV com pacote próprio (`.dev`), não um build debug | Instala ao lado do app da loja (assinatura diferente impediria substituir) e roda em modo release, com o desempenho real. |

### 9.3 Isenção de otimização de bateria (issue #18)

`BatteryOptimizationService.askIfNeeded()` roda ao abrir a `HomeScreen`: se o app não está isento, abre o diálogo do sistema (`ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, permissão `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`) e só repete após 7 dias (`shouldAsk`). Atenção: a política do Google Play restringe essa permissão; se a revisão questionar, justificar como app corporativo de coletor com sessão Telnet contínua.

### 9.2 Modo diagnóstico (issue #16)

`AppLog` faz heartbeat a cada 60 s; a resposta do painel traz `diagnostic` (`DiagnosticCommand`). `DiagnosticMode` liga por 30 min (máx. 60), não estende com comando repetido e só rearma quando o painel limpar o campo. Ligado: `minRemoteLevel = debug`, envio a cada 5 s e `TelnetService` registra rx/tx em debug (sem o conteúdo digitado). Expirado ou desligado: volta ao nível info.
