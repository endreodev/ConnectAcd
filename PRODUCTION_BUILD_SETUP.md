# Configuração de Secrets para Build de Produção

Para gerar builds assinados de produção, você precisa configurar os seguintes secrets no GitHub:

## 🔑 Secrets do GitHub Actions

Vá em: `Settings > Secrets and variables > Actions > New repository secret`

### 📱 Android (Obrigatório)

1. **ANDROID_KEYSTORE_BASE64**
   - Arquivo keystore convertido para base64
   - Como gerar: `base64 -i your-upload-key.jks | pbcopy` (macOS) ou `base64 your-upload-key.jks > keystore.txt` (Linux)

2. **ANDROID_KEYSTORE_PASSWORD**
   - Senha do arquivo keystore

3. **ANDROID_KEY_PASSWORD**
   - Senha da chave específica dentro do keystore

4. **ANDROID_KEY_ALIAS**
   - Alias da chave (nome da chave no keystore)

### 🍎 iOS (Opcional - se não configurado, gera IPA sem assinatura)

5. **IOS_P12_BASE64**
   - Certificado de distribuição (.p12) convertido para base64
   - Como gerar: `base64 -i YourCertificate.p12 | pbcopy`

6. **IOS_P12_PASSWORD**
   - Senha do certificado .p12

7. **IOS_PROVISIONING_PROFILE_BASE64**
   - Provisioning profile de distribuição convertido para base64
   - Como gerar: `base64 -i YourApp_Distribution.mobileprovision | pbcopy`

## 📋 Como Gerar Keystore Android

```bash
# Gerar novo keystore (se não tiver)
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload

# Converter para base64
base64 upload-keystore.jks > keystore-base64.txt
```

## 🍎 Como Preparar Certificados iOS

1. **Certificado de Distribuição**:
   - Acesse Apple Developer Portal
   - Certificates > Distribution > Apple Distribution
   - Baixe o certificado e exporte como .p12 do Keychain Access

2. **Provisioning Profile**:
   - Acesse Apple Developer Portal
   - Profiles > Distribution > App Store
   - Crie/baixe o provisioning profile para seu app

3. **Editar ExportOptions.plist**:
   - Abra `ios/ExportOptions.plist`
   - Substitua `YOUR_TEAM_ID` pelo seu Team ID
   - Substitua `Connect Baggio Distribution` pelo nome do seu provisioning profile

## ⚙️ Configuração Manual Local

Se quiser testar localmente, crie o arquivo `android/key.properties`:

```properties
storePassword=SUA_SENHA_KEYSTORE
keyPassword=SUA_SENHA_CHAVE
keyAlias=SEU_ALIAS
storeFile=../caminho/para/seu/keystore.jks
```

## 🚀 Após Configurar

1. **Commite as mudanças**
2. **Configure os secrets no GitHub**
3. **Faça push para main**
4. **O workflow gerará builds de produção assinados**

## 📦 Arquivos Gerados

- **app-release.apk**: APK assinado para instalação direta
- **app-release.aab**: Android App Bundle para Google Play Store
- **ConnectBaggio-appstore.ipa**: IPA assinado para App Store (se configurado)

## ⚠️ Notas Importantes

- **Android**: AAB é obrigatório para publicação na Play Store
- **iOS**: Se não configurar secrets iOS, será gerado IPA sem assinatura
- **Segurança**: Nunca commite arquivos de certificado ou senhas no repositório
- **Backup**: Guarde backup dos certificados e keystore em local seguro

## 🔧 Troubleshooting

### Android não assina
- Verifique se todos os 4 secrets Android estão configurados
- Confirme que o keystore base64 está correto
- Verifique senhas e alias

### iOS falha na assinatura
- Verifique se o certificado não expirou
- Confirme que o provisioning profile é de distribuição
- Verifique o Team ID no ExportOptions.plist

### Build falha
- Verifique logs do GitHub Actions
- Confirme que todos os secrets estão configurados
- Teste localmente primeiro