# 🔑 CONFIGURAÇÃO URGENTE - KEYSTORE DE PRODUÇÃO

## ⚠️ PROBLEMA IDENTIFICADO
O Google Play Console rejeitou seu upload porque o APK/AAB está assinado em **modo debug** em vez de **modo release**.

## 🚀 SOLUÇÃO RÁPIDA

### 1. Gerar Keystore de Produção

Execute no seu computador local:

```bash
# Gerar keystore de produção
keytool -genkey -v -keystore connect-baggio-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias connect-baggio

# Converter para base64 (Windows PowerShell)
[Convert]::ToBase64String([IO.File]::ReadAllBytes("connect-baggio-release.jks")) > keystore-base64.txt

# Ou no Linux/macOS
base64 connect-baggio-release.jks > keystore-base64.txt
```

### 2. Configurar Secrets no GitHub

Vá em: `https://github.com/endreodev/Connect_Baggio/settings/secrets/actions`

Adicione estes 4 secrets:

| Nome | Valor |
|------|-------|
| `ANDROID_KEYSTORE_BASE64` | Conteúdo do arquivo `keystore-base64.txt` |
| `ANDROID_KEYSTORE_PASSWORD` | Senha que você usou no keytool |
| `ANDROID_KEY_PASSWORD` | Mesma senha da chave |
| `ANDROID_KEY_ALIAS` | `connect-baggio` |

### 3. Exemplo de Configuração

```bash
# Exemplo do comando keytool (responda as perguntas)
keytool -genkey -v -keystore connect-baggio-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias connect-baggio

# Perguntas que aparecerão:
Enter keystore password: SuaSenhaSegura123
Re-enter new password: SuaSenhaSegura123
What is your first and last name? Seu Nome
What is the name of your organizational unit? Connect Baggio
What is the name of your organization? Sua Empresa
What is the name of your City or Locality? Sua Cidade
What is the name of your State or Province? Seu Estado
What is the two-letter country code for this unit? BR
Is CN=Seu Nome, OU=Connect Baggio, O=Sua Empresa, L=Sua Cidade, ST=Seu Estado, C=BR correct? yes

Enter key password for <connect-baggio>: [Enter para usar a mesma senha]
```

### 4. Secrets a Configurar

```
ANDROID_KEYSTORE_BASE64=UEsDBBQAAAAIAE9c... (conteúdo do base64)
ANDROID_KEYSTORE_PASSWORD=SuaSenhaSegura123
ANDROID_KEY_PASSWORD=SuaSenhaSegura123
ANDROID_KEY_ALIAS=connect-baggio
```

### 5. Após Configurar

1. Faça um novo commit (qualquer mudança)
2. Push para main
3. O workflow vai gerar AAB/APK assinados com release keystore
4. Upload para Google Play Console vai funcionar

## ⚠️ IMPORTANTE

- **NUNCA** commite o arquivo .jks no repositório
- **GUARDE** o keystore em local seguro (backup)
- **ANOTE** as senhas em local seguro
- Se perder o keystore, não conseguirá atualizar o app na Play Store

## 🎯 VERIFICAÇÃO

Depois de configurar os secrets e fazer novo build, o log deve mostrar:
```
Production keystore configured, using release signing
```

Em vez de:
```
Production keystore not configured, using debug signing for release build
```

