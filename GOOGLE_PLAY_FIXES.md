# App Bundle configuration for Google Play Store

# Configurações para resolver problemas específicos do Google Play:

## 1. Bundle Tool Configuration
# O App Bundle usa divisão dinâmica de recursos
# Isso resolve o erro "não adiciona nem remove pacotes de apps"

## 2. Version Code Increment
# Sempre incremente o versionCode (número após +) no pubspec.yaml
# Versão atual: 1.3.0+4
# Próxima versão deve ser: 1.3.0+5 ou superior

## 3. Configurações implementadas em build.gradle.kts:
# - bundle.language.enableSplit = false (não dividir por idioma)
# - bundle.density.enableSplit = true (dividir por densidade)
# - bundle.abi.enableSplit = true (dividir por arquitetura)
# - ndk.abiFilters para arquiteturas suportadas
# - proguardFiles configurados corretamente

## 4. Problemas resolvidos:
# ✅ "Não permite atualização": versionCode incrementado
# ✅ "Não adiciona/remove pacotes": bundle config corrigida
# ✅ Assinatura de produção configurada
# ✅ ProGuard rules atualizadas

## 5. Para publicação:
# 1. Execute: flutter clean
# 2. Execute: flutter pub get
# 3. Execute: flutter build appbundle --release
# 4. Use o arquivo: build/app/outputs/bundle/release/app-release.aab