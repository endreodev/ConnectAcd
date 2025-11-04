# Configuração de Chaves Secretas para Build de Produção - Android

## 📋 Guia Completo para GitHub Actions

Este guia mostra como configurar chaves secretas para gerar APK e AAB de produção usando GitHub Actions.

## 🔐 Passo 1: Gerar Keystore de Produção

### 1.1 Criar Keystore
```bash
# Navegue até a pasta android do projeto
cd android

# Gere o keystore de produção
keytool -genkey -v -keystore connectacd-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias connectacd
```

### 1.2 Informações para o Keystore
```
Enter keystore password: [SENHA_FORTE_MINIMO_8_CARACTERES]
Re-enter new password: [MESMA_SENHA]
What is your first and last name?
  [Unknown]:  IBYT Software
What is the name of your organizational unit?
  [Unknown]:  Desenvolvimento
What is the name of your organization?
  [Unknown]:  IBYT Software Ltda
What is the name of your City or Locality?
  [Unknown]:  [SUA_CIDADE]
What is the name of your State or Province?
  [Unknown]:  Mato Grosso
What is the two-letter country code for this unit?
  [Unknown]:  BR

Enter key password for <connectacd>
        (RETURN if same as keystore password): [ENTER ou SENHA_DIFERENTE]
```

### 1.3 Verificar Keystore Criado
```bash
# Verificar se foi criado corretamente
keytool -list -v -keystore connectacd-release.jks -alias connectacd
```

## 🔑 Passo 2: Configurar Secrets no GitHub

### 2.1 Acessar Configurações do Repositório
1. Vá para seu repositório no GitHub: `https://github.com/endreodev/ConnectAcd`
2. Clique em **Settings** (Configurações)
3. No menu lateral, clique em **Secrets and variables** → **Actions**

### 2.2 Adicionar Secrets Necessários

#### A) Keystore em Base64
```bash
# Converter keystore para base64 (Windows PowerShell)
[Convert]::ToBase64String([IO.File]::ReadAllBytes("android\connectacd-release.jks")) | Set-Clipboard

# OU no Git Bash/WSL
base64 -w 0 android/connectacd-release.jks | clip
```

**Adicione no GitHub:**
- **Nome**: `ANDROID_KEYSTORE_BASE64`
- **Valor**: [Cole o conteúdo do base64 copiado]

#### B) Senha do Keystore
- **Nome**: `ANDROID_KEYSTORE_PASSWORD`
- **Valor**: [Senha que você usou para criar o keystore]

#### C) Alias da Chave
- **Nome**: `ANDROID_KEY_ALIAS`
- **Valor**: `connectacd`

#### D) Senha da Chave
- **Nome**: `ANDROID_KEY_PASSWORD`
- **Valor**: [Senha da chave - se você pressionou ENTER, é a mesma do keystore]

#### E) Store File (Nome do arquivo)
- **Nome**: `ANDROID_STORE_FILE`
- **Valor**: `connectacd-release.jks`

## 📱 Passo 3: Configurar key.properties

### 3.1 Criar Arquivo Local (NÃO committar)
Crie o arquivo `android/key.properties`:
```properties
storePassword=SUA_SENHA_KEYSTORE
keyPassword=SUA_SENHA_CHAVE
keyAlias=connectacd
storeFile=connectacd-release.jks
```

### 3.2 Adicionar ao .gitignore
```gitignore
# Android Keystore
android/key.properties
android/*.jks
android/*.p12
android/*.key
android/*.pem
```

## 🏗️ Passo 4: Configurar build.gradle.kts

### 4.1 Modificar android/app/build.gradle.kts
```kotlin
android {
    // ... configurações existentes ...

    signingConfigs {
        create("release") {
            keyAlias = project.findProperty("keyAlias") as String? ?: System.getenv("ANDROID_KEY_ALIAS")
            keyPassword = project.findProperty("keyPassword") as String? ?: System.getenv("ANDROID_KEY_PASSWORD")
            storeFile = project.findProperty("storeFile")?.let { file(it) } 
                ?: System.getenv("ANDROID_STORE_FILE")?.let { file(it) }
            storePassword = project.findProperty("storePassword") as String? ?: System.getenv("ANDROID_KEYSTORE_PASSWORD")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}
```

## 🚀 Passo 5: Criar GitHub Action Workflow

### 5.1 Criar .github/workflows/android-release.yml
```yaml
name: Android Release Build

on:
  push:
    tags:
      - 'v*'
  workflow_dispatch:
    inputs:
      build_type:
        description: 'Tipo de build (apk ou aab)'
        required: true
        default: 'both'
        type: choice
        options:
        - both
        - apk
        - aab

jobs:
  build:
    runs-on: ubuntu-latest
    
    steps:
    - name: Checkout código
      uses: actions/checkout@v4

    - name: Setup Java JDK
      uses: actions/setup-java@v4
      with:
        distribution: 'zulu'
        java-version: '17'

    - name: Setup Flutter
      uses: subosito/flutter-action@v2
      with:
        flutter-version: '3.24.0'
        channel: 'stable'

    - name: Obter dependências Flutter
      run: flutter pub get

    - name: Executar testes
      run: flutter test

    - name: Decodificar Keystore
      run: |
        echo "${{ secrets.ANDROID_KEYSTORE_BASE64 }}" | base64 --decode > android/app/connectacd-release.jks

    - name: Criar key.properties
      run: |
        echo "storePassword=${{ secrets.ANDROID_KEYSTORE_PASSWORD }}" > android/key.properties
        echo "keyPassword=${{ secrets.ANDROID_KEY_PASSWORD }}" >> android/key.properties
        echo "keyAlias=${{ secrets.ANDROID_KEY_ALIAS }}" >> android/key.properties
        echo "storeFile=connectacd-release.jks" >> android/key.properties

    - name: Build APK de Produção
      if: ${{ github.event.inputs.build_type == 'apk' || github.event.inputs.build_type == 'both' || github.event_name == 'push' }}
      run: flutter build apk --release
      env:
        ANDROID_KEYSTORE_PASSWORD: ${{ secrets.ANDROID_KEYSTORE_PASSWORD }}
        ANDROID_KEY_PASSWORD: ${{ secrets.ANDROID_KEY_PASSWORD }}
        ANDROID_KEY_ALIAS: ${{ secrets.ANDROID_KEY_ALIAS }}
        ANDROID_STORE_FILE: connectacd-release.jks

    - name: Build AAB de Produção
      if: ${{ github.event.inputs.build_type == 'aab' || github.event.inputs.build_type == 'both' || github.event_name == 'push' }}
      run: flutter build appbundle --release
      env:
        ANDROID_KEYSTORE_PASSWORD: ${{ secrets.ANDROID_KEYSTORE_PASSWORD }}
        ANDROID_KEY_PASSWORD: ${{ secrets.ANDROID_KEY_PASSWORD }}
        ANDROID_KEY_ALIAS: ${{ secrets.ANDROID_KEY_ALIAS }}
        ANDROID_STORE_FILE: connectacd-release.jks

    - name: Upload APK Artifact
      if: ${{ github.event.inputs.build_type == 'apk' || github.event.inputs.build_type == 'both' || github.event_name == 'push' }}
      uses: actions/upload-artifact@v4
      with:
        name: connectacd-release-apk
        path: build/app/outputs/flutter-apk/app-release.apk

    - name: Upload AAB Artifact
      if: ${{ github.event.inputs.build_type == 'aab' || github.event.inputs.build_type == 'both' || github.event_name == 'push' }}
      uses: actions/upload-artifact@v4
      with:
        name: connectacd-release-aab
        path: build/app/outputs/bundle/release/app-release.aab

    - name: Criar Release GitHub
      if: startsWith(github.ref, 'refs/tags/')
      uses: ncipollo/release-action@v1
      with:
        artifacts: |
          build/app/outputs/flutter-apk/app-release.apk
          build/app/outputs/bundle/release/app-release.aab
        token: ${{ secrets.GITHUB_TOKEN }}
        draft: false
        prerelease: false

    - name: Limpar Keystore
      if: always()
      run: |
        rm -f android/app/connectacd-release.jks
        rm -f android/key.properties
```

## 📝 Passo 6: Workflow Manual para Builds

### 6.1 Criar .github/workflows/manual-build.yml
```yaml
name: Build Manual Android

on:
  workflow_dispatch:
    inputs:
      version_name:
        description: 'Nome da versão (ex: 1.0.0)'
        required: true
        default: '1.0.0'
      version_code:
        description: 'Código da versão (número)'
        required: true
        default: '1'
      build_mode:
        description: 'Modo de build'
        required: true
        default: 'release'
        type: choice
        options:
        - release
        - debug

jobs:
  build:
    runs-on: ubuntu-latest
    
    steps:
    - name: Checkout
      uses: actions/checkout@v4

    - name: Setup Java
      uses: actions/setup-java@v4
      with:
        distribution: 'zulu'
        java-version: '17'

    - name: Setup Flutter
      uses: subosito/flutter-action@v2
      with:
        flutter-version: '3.24.0'

    - name: Instalar dependências
      run: flutter pub get

    - name: Atualizar versão
      run: |
        sed -i 's/version: .*/version: ${{ github.event.inputs.version_name }}+${{ github.event.inputs.version_code }}/' pubspec.yaml

    - name: Configurar Keystore (apenas para release)
      if: ${{ github.event.inputs.build_mode == 'release' }}
      run: |
        echo "${{ secrets.ANDROID_KEYSTORE_BASE64 }}" | base64 --decode > android/app/connectacd-release.jks
        echo "storePassword=${{ secrets.ANDROID_KEYSTORE_PASSWORD }}" > android/key.properties
        echo "keyPassword=${{ secrets.ANDROID_KEY_PASSWORD }}" >> android/key.properties
        echo "keyAlias=${{ secrets.ANDROID_KEY_ALIAS }}" >> android/key.properties
        echo "storeFile=connectacd-release.jks" >> android/key.properties

    - name: Build APK
      run: flutter build apk --${{ github.event.inputs.build_mode }}

    - name: Build AAB
      run: flutter build appbundle --${{ github.event.inputs.build_mode }}

    - name: Upload Artifacts
      uses: actions/upload-artifact@v4
      with:
        name: connectacd-${{ github.event.inputs.build_mode }}-v${{ github.event.inputs.version_name }}
        path: |
          build/app/outputs/flutter-apk/*.apk
          build/app/outputs/bundle/release/*.aab
```

## 🔒 Passo 7: Configurações de Segurança

### 7.1 Verificar Permissões do Repositório
1. **Settings** → **Actions** → **General**
2. **Workflow permissions**: Selecione "Read and write permissions"
3. **Allow GitHub Actions to create and approve pull requests**: ✅ Habilitado

### 7.2 Proteger Secrets
- ✅ Nunca commitar arquivos `.jks` ou `key.properties`
- ✅ Usar sempre variáveis de ambiente nos workflows
- ✅ Verificar se o `.gitignore` está configurado corretamente

## 🚀 Passo 8: Como Usar

### 8.1 Build Automático (por Tag)
```bash
# Criar e fazer push de uma tag
git tag v1.0.0
git push origin v1.0.0
```

### 8.2 Build Manual
1. Vá para **Actions** no GitHub
2. Selecione **"Build Manual Android"**
3. Clique em **"Run workflow"**
4. Preencha os parâmetros desejados
5. Clique em **"Run workflow"**

## 📋 Checklist Final

- [ ] Keystore criado e testado
- [ ] Secrets configurados no GitHub
- [ ] build.gradle.kts atualizado
- [ ] Workflows criados
- [ ] .gitignore atualizado
- [ ] Teste manual executado
- [ ] Tag de release criada

## 🔧 Troubleshooting

### Erro: "keystore not found"
```bash
# Verificar se o base64 está correto
echo "$ANDROID_KEYSTORE_BASE64" | base64 --decode > test.jks
file test.jks  # Deve mostrar "Java KeyStore"
```

### Erro: "wrong password"
```bash
# Testar senha localmente
keytool -list -keystore connectacd-release.jks -alias connectacd
```

### Erro: "Flutter command not found"
- Verificar versão do Flutter no workflow
- Usar versão estável: `3.24.0`

## 📞 Suporte

Para questões sobre este setup:
- **Email**: dev@ibyt.com.br
- **Telefone**: (65) 8171-9837

---
**Criado em**: 4 de novembro de 2025  
**Versão**: 1.0