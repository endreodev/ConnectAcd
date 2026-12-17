# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Connect Acd: a Flutter Telnet client used on Zebra handheld scanners. **Android only**: it ships through Google Play, and the iOS, macOS, web, Linux and Windows folders were removed. Package name is `connectacd` (imports use `package:connectacd/...`). The Android applicationId is `com.ibyt.connect_acd`. Code comments, UI strings, commit messages and docs are in Brazilian Portuguese. Keep new user-facing text in pt-BR.

## Documentation

- [README.md](README.md): the single user/maintainer doc page (features, dev setup, build/signing/CI, Google Play publishing, DataWedge testing, Android compatibility, troubleshooting, version history). Do not add new root-level `*.md` notes; extend the README section instead.
- [docs/TDD.md](docs/TDD.md): Technical Design Document (architecture, flows, Telnet protocol, licensing rules, persistence, decisions, known issues). **Read it before changing Telnet, licensing, DataWedge or persistence code, and update it in the same change** when a flow, rule, decision or known issue changes. Section 12 lists open known issues.

## Fluxo obrigatório de entrega (toda solicitação)

Regra do responsável pelo projeto: **nada é aplicado direto em produção**. Todo pedido de mudança (bug, melhoria, ajuste de build ou de processo) segue estes passos, nesta ordem. Não pule etapas, mesmo para mudanças pequenas.

1. **Issue.** Crie uma issue no GitHub por problema/mudança com `gh issue create`, usando o formato de `.github/ISSUE_TEMPLATE/bug.md` (bug) ou `melhoria.md` (melhoria): todas as seções preenchidas, causa com `arquivo:linha`, critérios de aceite e plano de testes (automatizados + manuais no app DEV). Um problema = uma issue.
2. **Branch.** Atualize a `release` (`git checkout release && git pull`) e crie `issue/<número>-<resumo-curto>` a partir dela. Nunca trabalhe direto na `main` nem na `release`.
3. **Teste primeiro.** Escreva o teste automatizado que reproduz o bug ou descreve o comportamento novo e confirme que ele falha antes da correção (regras de teste abaixo).
4. **Implementação.** Faça a mudança mínima que resolve a issue, seguindo as regras de implementação abaixo.
5. **Validação local.** `flutter analyze --no-fatal-infos` sem erros/warnings novos e `flutter test` 100% verde.
6. **Documentação.** Atualize `docs/TDD.md` (fluxos, regras, decisões, pendências da seção 12) e o `README.md` quando o comportamento, o build ou o processo mudar.
7. **Commit.** Mensagem em pt-BR, no formato `tipo: descrição (#número)` (tipos: `fix`, `feat`, `ci`, `docs`, `refactor`, `test`), com a linha de co-autoria.
8. **Release / app DEV.** Faça merge `--no-ff` da branch na `release` e dê push na `release`. O workflow `dev.yml` roda análise e testes e publica o **app DEV** (`com.ibyt.connect_acd.dev`, "ConnectACD DEV") na pré-release `dev` do GitHub. Acompanhe o CI até terminar; se falhar, corrija na mesma branch.
9. **APK de teste e pedido de aprovação.** Gere também o APK DEV localmente (`CONNECTACD_DEV_BUILD=true flutter build apk --release`, com JDK 17) e **envie ao responsável** (quando o pedido vier pelo WhatsApp, copie o APK para a pasta de envio da tarefa; não commite o APK). Comente em cada issue o link da pré-release `dev`, o que foi feito, o comportamento esperado e o plano de testes manuais no coletor. Informe o responsável e **pare**: não faça merge na `main` sem a aprovação explícita dele nesta conversa (ex.: "aprovado", "pode subir para produção").
10. **Produção (só após aprovação).** Suba a versão em `pubspec.yaml` (`x.y.z+build`, build sempre maior; padrão de incremento: +100000) se ainda não foi feito no ciclo, faça merge `release` → `main` (PR com `gh pr create --base main --head release` e merge), acompanhe o `dart.yml` até a release de produção sair, feche as issues com o link da release e lembre o responsável de enviar o AAB e o `mapping.txt` ao Google Play.

Execução: quando o responsável pedir, o trabalho dos passos 1 a 9 pode rodar em um agente em segundo plano. O agente parte sempre da `release`, nunca faz merge na `release`/`main` por conta própria sem o fluxo acima e entrega o APK de teste ao final; o merge para a `main` só acontece depois do aviso de aprovação.

Se o pedido for reprovado no teste, a issue continua aberta: corrija em nova branch a partir da `release`, repita a partir do passo 3 e gere novo app DEV.

## Regras de implementação

- Mudança mínima e focada na issue. Não refatore nem "melhore" código fora do escopo; anote o que encontrar como nova issue ou na seção 12 do TDD.
- Leia o TDD da área antes de mexer. As regras de licença (TDD 7.3), do protocolo Telnet (TDD 4.3) e as decisões (TDD 13) não podem ser quebradas sem issue própria que discuta a mudança.
- Toda escrita no socket Telnet passa por `TelnetProtocol.encode`. Nunca `Socket.write`.
- Mudança de schema: suba `_databaseVersion` e crie o passo em `_onUpgrade` preservando dados.
- URLs, chaves e valores de configuração ficam em constantes nomeadas (uma fonte só), nunca repetidos literalmente.
- Código que depende de plataforma ou de rede deve ter a decisão separada em função pura testável (ex.: `SocketConfig.keepAliveOptions`).
- O app de produção mantém pacote `com.ibyt.connect_acd`, perfil DataWedge `ConnectAcdProfile` e ação `com.ibyt.connect_acd.SCAN`. Nada que dependa do pacote pode ser fixado no código: derive de `packageName`/`${applicationId}` para o app DEV continuar funcionando.
- Textos de tela, comentários, commits e documentação em pt-BR.
- Não altere a `api_key` de licença nem a torne configurável.
- Nunca commite keystore, senhas, `key.properties` ou credenciais, nem em documentação.

## Regras de teste

- Todo bug corrigido ganha um teste que **falha sem a correção** e passa com ela. Toda funcionalidade nova ganha testes do comportamento.
- Testes ficam em `test/<arquivo_testado>_test.dart`, com nomes em pt-BR descrevendo o comportamento (`'android usa as opções TCP do Linux'`).
- Sem rede e sem aparelho nos testes: injete dependências (ex.: `LicenseService.httpClient`, `LicenseService.clock`) e use `SharedPreferences.setMockInitialValues`; isole o que depende de `Platform` em funções puras.
- Não apague nem enfraqueça testes existentes para fazer a build passar. Se um teste antigo estiver errado, isso vira assunto da issue.
- O que não dá para automatizar (scanner, coletor real, servidor Protheus, Google Play) entra no plano de testes manuais da issue, para o responsável conferir no app DEV.
- Antes de qualquer merge na `release` ou na `main`: `flutter analyze --no-fatal-infos` e `flutter test` locais verdes; o CI repete os dois.

## Commands

```bash
flutter pub get
flutter run                                        # debug on attached device
flutter analyze                                    # lints: package:flutter_lints/flutter.yaml
flutter test                                       # all tests
flutter test test/license_service_test.dart        # one file
flutter test --plain-name "<test name>"            # one test by name
flutter build apk --release
flutter build appbundle --release                  # Play Store AAB
flutter build apk --dart-define=IBYT_LICENSE_CODE=XXXX-XXXX   # optional built-in license code
```

CI uses Flutter 3.35.2 and JDK 17 (`.github/workflows/dart.yml`); Dart SDK is `^3.8.1`. The Gradle build (Kotlin 2.1.0) fails on JDK 25 with an error that is only the Java version string, so use JDK 17 locally too.

## Versioning and release

- `version:` in `pubspec.yaml` (`name+build`) drives Android `versionName`/`versionCode`. Every Play Store upload needs a higher build number.
- Branches: `main` = production, `release` = staging (homologação), `issue/<n>-<slug>` = work. Never push directly to `main`; it only receives the approved `release` (see the mandatory flow above).
- Every push to `release` runs `.github/workflows/dev.yml`: analyze + tests + the DEV APK (`CONNECTACD_DEV_BUILD=true` → applicationId `com.ibyt.connect_acd.dev`, label "ConnectACD DEV", versionName `x.y.z-dev`), published as the rolling GitHub pre-release `dev`.
- Every push to `main` runs `.github/workflows/dart.yml`: analyze + tests + APK and AAB, then deletes and recreates the GitHub release and tag `v<version>`. If you push without bumping the version, the existing release for that version is overwritten.
- Release signing reads `android/key.properties` (template: `android/key.properties.example`) or the `KEY_ALIAS`/`KEY_PASSWORD`/`STORE_PASSWORD`/`KEYSTORE_FILE` env vars. Without them the build falls back to debug signing. R8/ProGuard is on (`android/app/proguard-rules.pro`), and the mapping file is published with each release.
- `minSdk 24`, `targetSdk 36`.

## Architecture

**Startup flow:** `main.dart` sets up global error handling: `runZonedGuarded`, `FlutterError.onError`, and a `PlatformDispatcher` handler that swallows errors in release builds. It then shows `SplashScreen`. The splash starts `LicenseService.syncValidity()` in parallel and waits at most about 1s for it, then replaces itself with `HomeScreen`. The license is **not** enforced at app open. It is enforced in `HomeScreen._ensureLicensed()` when the user connects to a server, which opens `LicenseActivationScreen` if needed.

**State:** `provider` with two `ChangeNotifier`s:
- `ConnectionProvider`: CRUD for saved connections, backed by `DatabaseService`.
- `ConnectionManager`: a **singleton** registry of live `TelnetService` sessions. Minimizing the app does **not** drop sessions (issue #7): `ConnectionManager` starts `KeepAliveService` (native foreground service `ConnectionKeepAliveService`: WifiLock + partial WakeLock + notification) while any session is open, and `TelnetService` sends an `IAC NOP` heartbeat after 25 s without writes. Sessions end on Sair, real connection loss or process death.

**Persistence:** `DatabaseService` uses sqflite (it still has a legacy SharedPreferences path for web behind `kIsWeb`, now dead code). The schema version is `_databaseVersion` (currently 3). Schema changes need a bump plus an `_onUpgrade` step, which rebuilds the table through a `*_new` copy.

**Telnet:** `TelnetService` wraps a raw `dart:io` `Socket`. The servers are TOTVS Protheus ADVPL (SIGAACD) screens, which use Windows-1252 and send IAC AYT (`ff f6`) many times per second. `TelnetProtocol` (same file, tested in `test/telnet_protocol_test.dart`) is a stateful parser that strips IAC commands across packet boundaries, answers option negotiation once per option (accepts server ECHO/SGA, offers SGA and TTYPE=`VT100`, refuses the rest), and decodes/encodes text as Windows-1252 in both directions. All writes, including credentials, must go through `TelnetProtocol.encode`, not `Socket.write` (which would send UTF-8). If credentials are set, it writes username and then password with `\r\n` after a 500 ms delay. `SocketConfig` applies TCP keep-alive through raw socket options. `TerminalScreen` renders with the `xterm` package (`Terminal`/`TerminalView`). It replaces the system keyboard with `widgets/custom_keyboard.dart`: the soft keyboard is hidden on purpose and focus is reclaimed, which is what the recent "up down" keyboard commits were about. It keeps the screen awake through `WakelockService`.

**Barcode scanning (Zebra DataWedge):** this is native Android code in `android/app/src/main/kotlin/com/ibyt/connect_acd/MainActivity.kt`. It creates and configures a DataWedge profile with intent output and keyboard output disabled, receives scan intents, and forwards barcodes to Dart over the `MethodChannel` named `com.symbol.datawedge.api`. The profile name and the scan intent action are derived from the package (`ConnectAcdProfile` + `com.ibyt.connect_acd.SCAN` in production, `ConnectAcdDevProfile` + `com.ibyt.connect_acd.dev.SCAN` in the DEV app; the manifest uses `${applicationId}.SCAN`). `TerminalScreen` listens on that channel and also detects keyboard-wedge style fast keystroke bursts (`_barcodeBuffer` and a timer). Note: `DataWedgeTestService` / `DataWedgeValidationScreen` call a different channel (`com.ibyt.connect_acd/scanner`) that `MainActivity` does not register. Those calls fail silently. README section 6 describes manual device testing.

**Licensing (`services/license_service.dart`):** static class, unit-tested in `test/license_service_test.dart`. It POSTs `{api_key, code, device_uid, platform}` to `https://ibyt.com.br/api/license.php` and caches the answer in SharedPreferences (code, start/expiry dates, `licensed`, `status`, a generated device UUID). Design rules to preserve:
- `isLicenseValid()` uses only cached data. The server is queried only when the cached license is invalid, or within `serverCheckDays` (10) of expiry.
- 5xx responses, malformed responses and network errors never clear a cached license.
- A wrong code typed during `activate()` does not overwrite a saved valid license.
- A response with no `client` means the code was not found. A response without dates (e.g. a device in `pending` status) does not change the validity period.
- Tests inject `LicenseService.httpClient` (a `MockClient`) and `LicenseService.clock`, and call `resetForTesting()` plus `SharedPreferences.setMockInitialValues` between cases.

**Theme:** green/yellow Material 3 theme built in `main.dart` (`_buildJohnDeereTheme`).
