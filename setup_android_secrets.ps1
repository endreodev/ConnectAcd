# Script PowerShell para Configurar Chaves Android no GitHub
# Configuração de Secrets para Build de Produção

Write-Host "CONFIGURACAO DE CHAVES ANDROID PARA GITHUB ACTIONS" -ForegroundColor Cyan
Write-Host "=================================================" -ForegroundColor Cyan

# Função para ler input com validação
function Read-ValidInput {
    param(
        [string]$Prompt,
        [bool]$IsPassword = $false,
        [bool]$IsOptional = $false
    )
    
    do {
        if ($IsPassword) {
            $input = Read-Host -Prompt $Prompt -AsSecureString
            $input = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($input))
        } else {
            $input = Read-Host -Prompt $Prompt
        }
        
        if (-not $IsOptional -and [string]::IsNullOrWhiteSpace($input)) {
            Write-Host "ERRO: Este campo e obrigatorio!" -ForegroundColor Red
        }
    } while (-not $IsOptional -and [string]::IsNullOrWhiteSpace($input))
    
    return $input
}

# Verificar se está na pasta correta
if (-not (Test-Path "pubspec.yaml")) {
    Write-Host "ERRO: Execute este script na pasta raiz do projeto Flutter!" -ForegroundColor Red
    exit 1
}

Write-Host "`nINFO: Este script ira:" -ForegroundColor Yellow
Write-Host "   1. Gerar um keystore de produção Android" -ForegroundColor White
Write-Host "   2. Converter o keystore para Base64" -ForegroundColor White
Write-Host "   3. Mostrar os valores para configurar no GitHub Secrets" -ForegroundColor White
Write-Host "   4. Criar arquivo key.properties local (não será commitado)" -ForegroundColor White

$continue = Read-Host "`nPERGUNTA: Deseja continuar? (s/N)"
if ($continue -notmatch '^[Ss]$') {
    Write-Host "Operação cancelada." -ForegroundColor Yellow
    exit 0
}

# Coletar informações para o keystore
Write-Host "`nCOLETANDO: Coletando informacoes para o keystore:" -ForegroundColor Green

$keystoreAlias = "connectacd"
$keystoreFile = "connectacd-release.jks"
$keystorePath = "android\app\$keystoreFile"

Write-Host "   Alias: $keystoreAlias" -ForegroundColor White
Write-Host "   Arquivo: $keystoreFile" -ForegroundColor White

$keystorePassword = Read-ValidInput "SENHA: Senha do keystore (minimo 8 caracteres)" -IsPassword $true
$keyPassword = Read-ValidInput "CHAVE: Senha da chave (Enter para usar a mesma do keystore)" -IsPassword $true -IsOptional $true

if ([string]::IsNullOrWhiteSpace($keyPassword)) {
    $keyPassword = $keystorePassword
    Write-Host "   Usando a mesma senha para a chave." -ForegroundColor Gray
}

$orgName = Read-ValidInput "ORGANIZACAO: Nome da organizacao (ex: IBYT Software)"
$orgUnit = Read-ValidInput "UNIDADE: Unidade organizacional (ex: Desenvolvimento)" -IsOptional $true
$city = Read-ValidInput "CIDADE: Cidade (ex: Cuiaba)"
$state = Read-ValidInput "ESTADO: Estado (ex: Mato Grosso)"
$country = "BR"

if ([string]::IsNullOrWhiteSpace($orgUnit)) {
    $orgUnit = "Desenvolvimento"
}

Write-Host "`nGERANDO: Gerando keystore..." -ForegroundColor Green

# Verificar se keytool está disponível
try {
    $keytoolVersion = & keytool -help 2>$null
    if ($LASTEXITCODE -ne 0) {
        throw "Keytool não encontrado"
    }
} catch {
    Write-Host "ERRO: Keytool nao encontrado!" -ForegroundColor Red
    Write-Host "   Instale o Java JDK ou adicione-o ao PATH" -ForegroundColor Yellow
    Write-Host "   Download: https://adoptium.net/" -ForegroundColor Blue
    exit 1
}

# Criar pasta android/app se não existir
if (-not (Test-Path "android\app")) {
    New-Item -ItemType Directory -Path "android\app" -Force | Out-Null
}

# Remover keystore existente se houver
if (Test-Path $keystorePath) {
    Write-Host "AVISO: Keystore existente encontrado. Removendo..." -ForegroundColor Yellow
    Remove-Item $keystorePath -Force
}

try {
    # Construir o Distinguished Name (DN) para o keytool
    $dname = "CN=$orgName, OU=$orgUnit, O=$orgName, L=$city, ST=$state, C=$country"
    
    Write-Host "   Gerando com informacoes: $dname" -ForegroundColor Gray
    Write-Host "   Executando keytool..." -ForegroundColor Gray
    
    # Usar invocacao direta do keytool com operador &
    $keytoolOutput = & keytool -genkeypair -v `
        -keystore $keystorePath `
        -alias $keystoreAlias `
        -keyalg RSA `
        -keysize 2048 `
        -validity 10000 `
        -storepass $keystorePassword `
        -keypass $keyPassword `
        -dname $dname 2>&1
    
    if ($LASTEXITCODE -ne 0) {
        throw "Keytool falhou com codigo $LASTEXITCODE`: $keytoolOutput"
    }
    
    Write-Host "SUCESSO: Keystore criado com sucesso!" -ForegroundColor Green
    
} catch {
    Write-Host "ERRO: Erro ao gerar keystore: $_" -ForegroundColor Red
    exit 1
}

# Verificar se o keystore foi criado
if (-not (Test-Path $keystorePath)) {
    Write-Host "ERRO: Keystore nao foi criado!" -ForegroundColor Red
    exit 1
}

Write-Host "`nVERIFICANDO: Verificando keystore..." -ForegroundColor Green
try {
    $verifyOutput = & keytool -list -v `
        -keystore $keystorePath `
        -alias $keystoreAlias `
        -storepass $keystorePassword 2>&1
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "SUCESSO: Keystore verificado com sucesso!" -ForegroundColor Green
    } else {
        Write-Host "AVISO: Aviso na verificacao: $verifyOutput" -ForegroundColor Yellow
    }
} catch {
    Write-Host "AVISO: Nao foi possivel verificar o keystore: $_" -ForegroundColor Yellow
}

# Converter para Base64
Write-Host "`nCONVERTENDO: Convertendo keystore para Base64..." -ForegroundColor Green
try {
    $keystoreBytes = [System.IO.File]::ReadAllBytes((Resolve-Path $keystorePath))
    $keystoreBase64 = [System.Convert]::ToBase64String($keystoreBytes)
    Write-Host "SUCESSO: Conversao para Base64 realizada!" -ForegroundColor Green
} catch {
    Write-Host "ERRO: Erro ao converter para Base64: $_" -ForegroundColor Red
    exit 1
}

# Criar key.properties local
Write-Host "`nCRIANDO: Criando key.properties local..." -ForegroundColor Green
$keyPropertiesContent = @"
storePassword=$keystorePassword
keyPassword=$keyPassword
keyAlias=$keystoreAlias
storeFile=$keystoreFile
"@

try {
    $keyPropertiesContent | Out-File -FilePath "android\key.properties" -Encoding UTF8
    Write-Host "SUCESSO: Arquivo key.properties criado!" -ForegroundColor Green
} catch {
    Write-Host "ERRO: Erro ao criar key.properties: $_" -ForegroundColor Red
}

# Mostrar resumo
Write-Host "`n" -NoNewline
Write-Host "SUCESSO: CONFIGURACAO CONCLUIDA!" -ForegroundColor Green -BackgroundColor Black
Write-Host "=========================" -ForegroundColor Green

Write-Host "`nINFO: Secrets para configurar no GitHub:" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

Write-Host "`nCHAVE: ANDROID_KEYSTORE_BASE64:" -ForegroundColor Yellow
Write-Host $keystoreBase64 -ForegroundColor White

Write-Host "`nCHAVE: ANDROID_KEYSTORE_PASSWORD:" -ForegroundColor Yellow
Write-Host $keystorePassword -ForegroundColor White

Write-Host "`nCHAVE: ANDROID_KEY_PASSWORD:" -ForegroundColor Yellow
Write-Host $keyPassword -ForegroundColor White

Write-Host "`nCHAVE: ANDROID_KEY_ALIAS:" -ForegroundColor Yellow
Write-Host $keystoreAlias -ForegroundColor White

Write-Host "`nCHAVE: ANDROID_STORE_FILE:" -ForegroundColor Yellow
Write-Host $keystoreFile -ForegroundColor White

Write-Host "`nCOMO: Como configurar no GitHub:" -ForegroundColor Cyan
Write-Host "1. Acesse: https://github.com/endreodev/ConnectAcd/settings/secrets/actions" -ForegroundColor White
Write-Host "2. Clique em `"New repository secret`"" -ForegroundColor White
Write-Host "3. Adicione cada secret com o nome exato mostrado acima" -ForegroundColor White
Write-Host "4. Cole o valor correspondente" -ForegroundColor White

Write-Host "`n⚠️ IMPORTANTE:" -ForegroundColor Red
Write-Host "- Mantenha essas informações em local seguro" -ForegroundColor Yellow
Write-Host "- O keystore está em: $keystorePath" -ForegroundColor Yellow
Write-Host "- NUNCA commite o arquivo .jks ou key.properties" -ForegroundColor Yellow
Write-Host "- Faça backup do keystore em local seguro" -ForegroundColor Yellow

# Oferecer para copiar o Base64 para clipboard
try {
    $keystoreBase64 | Set-Clipboard
    Write-Host "`nSUCESSO: Base64 copiado para a area de transferencia!" -ForegroundColor Green
} catch {
    Write-Host "`nINFO: Copie manualmente o Base64 mostrado acima" -ForegroundColor Yellow
}

Write-Host "`nSUCESSO: Setup concluido! Agora configure os secrets no GitHub." -ForegroundColor Green
Read-Host "`nPressione Enter para finalizar"