# Script PowerShell para Configurar Chaves Android no GitHub
# Configuração de Secrets para Build de Produção

Write-Host "🔐 Configuração de Chaves Android para GitHub Actions" -ForegroundColor Cyan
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
            Write-Host "❌ Este campo é obrigatório!" -ForegroundColor Red
        }
    } while (-not $IsOptional -and [string]::IsNullOrWhiteSpace($input))
    
    return $input
}

# Verificar se está na pasta correta
if (-not (Test-Path "pubspec.yaml")) {
    Write-Host "❌ Execute este script na pasta raiz do projeto Flutter!" -ForegroundColor Red
    exit 1
}

Write-Host "`n📋 Este script irá:" -ForegroundColor Yellow
Write-Host "   1. Gerar um keystore de produção Android" -ForegroundColor White
Write-Host "   2. Converter o keystore para Base64" -ForegroundColor White
Write-Host "   3. Mostrar os valores para configurar no GitHub Secrets" -ForegroundColor White
Write-Host "   4. Criar arquivo key.properties local (não será commitado)" -ForegroundColor White

$continue = Read-Host "`n❓ Deseja continuar? (s/N)"
if ($continue -notmatch '^[Ss]$') {
    Write-Host "Operação cancelada." -ForegroundColor Yellow
    exit 0
}

# Coletar informações para o keystore
Write-Host "`n📝 Coletando informações para o keystore:" -ForegroundColor Green

$keystoreAlias = "connectacd"
$keystoreFile = "connectacd-release.jks"
$keystorePath = "android\app\$keystoreFile"

Write-Host "   Alias: $keystoreAlias" -ForegroundColor White
Write-Host "   Arquivo: $keystoreFile" -ForegroundColor White

$keystorePassword = Read-ValidInput "🔑 Senha do keystore (mínimo 8 caracteres)" -IsPassword $true
$keyPassword = Read-ValidInput "🔐 Senha da chave (Enter para usar a mesma do keystore)" -IsPassword $true -IsOptional $true

if ([string]::IsNullOrWhiteSpace($keyPassword)) {
    $keyPassword = $keystorePassword
    Write-Host "   Usando a mesma senha para a chave." -ForegroundColor Gray
}

$orgName = Read-ValidInput "🏢 Nome da organização (ex: IBYT Software)"
$orgUnit = Read-ValidInput "🏭 Unidade organizacional (ex: Desenvolvimento)" -IsOptional $true
$city = Read-ValidInput "🏙️ Cidade (ex: Cuiabá)"
$state = Read-ValidInput "🗺️ Estado (ex: Mato Grosso)"
$country = "BR"

if ([string]::IsNullOrWhiteSpace($orgUnit)) {
    $orgUnit = "Desenvolvimento"
}

Write-Host "`n🔨 Gerando keystore..." -ForegroundColor Green

# Verificar se keytool está disponível
try {
    $keytoolVersion = & keytool -help 2>$null
    if ($LASTEXITCODE -ne 0) {
        throw "Keytool não encontrado"
    }
} catch {
    Write-Host "❌ Keytool não encontrado!" -ForegroundColor Red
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
    Write-Host "⚠️ Keystore existente encontrado. Removendo..." -ForegroundColor Yellow
    Remove-Item $keystorePath -Force
}

# Criar arquivo de respostas para keytool
$answersFile = "android\app\keystore_answers.txt"
@"
$keystorePassword
$keyPassword
$orgName
$orgUnit
$orgName
$city
$state
$country
yes

"@ | Out-File -FilePath $answersFile -Encoding ASCII

try {
    # Gerar keystore
    $keytoolCmd = "keytool -genkey -v -keystore `"$keystorePath`" -keyalg RSA -keysize 2048 -validity 10000 -alias $keystoreAlias"
    
    Write-Host "   Executando: $keytoolCmd" -ForegroundColor Gray
    
    $process = Start-Process -FilePath "keytool" -ArgumentList "-genkey", "-v", "-keystore", $keystorePath, "-keyalg", "RSA", "-keysize", "2048", "-validity", "10000", "-alias", $keystoreAlias -NoNewWindow -PassThru -RedirectStandardInput $answersFile -RedirectStandardOutput "android\app\keytool_output.txt" -RedirectStandardError "android\app\keytool_error.txt"
    
    $process.WaitForExit()
    
    if ($process.ExitCode -ne 0) {
        $errorOutput = Get-Content "android\app\keytool_error.txt" -Raw
        throw "Keytool falhou: $errorOutput"
    }
    
    Write-Host "✅ Keystore criado com sucesso!" -ForegroundColor Green
    
} catch {
    Write-Host "❌ Erro ao gerar keystore: $_" -ForegroundColor Red
    exit 1
} finally {
    # Limpar arquivo temporário
    if (Test-Path $answersFile) {
        Remove-Item $answersFile -Force
    }
    if (Test-Path "android\app\keytool_output.txt") {
        Remove-Item "android\app\keytool_output.txt" -Force
    }
    if (Test-Path "android\app\keytool_error.txt") {
        Remove-Item "android\app\keytool_error.txt" -Force
    }
}

# Verificar se o keystore foi criado
if (-not (Test-Path $keystorePath)) {
    Write-Host "❌ Keystore não foi criado!" -ForegroundColor Red
    exit 1
}

Write-Host "`n🔍 Verificando keystore..." -ForegroundColor Green
try {
    $verifyProcess = Start-Process -FilePath "keytool" -ArgumentList "-list", "-v", "-keystore", $keystorePath, "-alias", $keystoreAlias, "-storepass", $keystorePassword -NoNewWindow -PassThru -RedirectStandardOutput "android\app\verify_output.txt" -RedirectStandardError "android\app\verify_error.txt"
    $verifyProcess.WaitForExit()
    
    if ($verifyProcess.ExitCode -eq 0) {
        Write-Host "✅ Keystore verificado com sucesso!" -ForegroundColor Green
    } else {
        $errorOutput = Get-Content "android\app\verify_error.txt" -Raw
        Write-Host "⚠️ Aviso na verificação: $errorOutput" -ForegroundColor Yellow
    }
} catch {
    Write-Host "⚠️ Não foi possível verificar o keystore: $_" -ForegroundColor Yellow
} finally {
    if (Test-Path "android\app\verify_output.txt") {
        Remove-Item "android\app\verify_output.txt" -Force
    }
    if (Test-Path "android\app\verify_error.txt") {
        Remove-Item "android\app\verify_error.txt" -Force
    }
}

# Converter para Base64
Write-Host "`n🔄 Convertendo keystore para Base64..." -ForegroundColor Green
try {
    $keystoreBytes = [System.IO.File]::ReadAllBytes((Resolve-Path $keystorePath))
    $keystoreBase64 = [System.Convert]::ToBase64String($keystoreBytes)
    Write-Host "✅ Conversão para Base64 realizada!" -ForegroundColor Green
} catch {
    Write-Host "❌ Erro ao converter para Base64: $_" -ForegroundColor Red
    exit 1
}

# Criar key.properties local
Write-Host "`n📄 Criando key.properties local..." -ForegroundColor Green
$keyPropertiesContent = @"
storePassword=$keystorePassword
keyPassword=$keyPassword
keyAlias=$keystoreAlias
storeFile=$keystoreFile
"@

try {
    $keyPropertiesContent | Out-File -FilePath "android\key.properties" -Encoding UTF8
    Write-Host "✅ Arquivo key.properties criado!" -ForegroundColor Green
} catch {
    Write-Host "❌ Erro ao criar key.properties: $_" -ForegroundColor Red
}

# Mostrar resumo
Write-Host "`n" -NoNewline
Write-Host "🎉 CONFIGURAÇÃO CONCLUÍDA!" -ForegroundColor Green -BackgroundColor Black
Write-Host "=========================" -ForegroundColor Green

Write-Host "`n📋 Secrets para configurar no GitHub:" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

Write-Host "`n🔐 ANDROID_KEYSTORE_BASE64:" -ForegroundColor Yellow
Write-Host $keystoreBase64 -ForegroundColor White

Write-Host "`n🔐 ANDROID_KEYSTORE_PASSWORD:" -ForegroundColor Yellow
Write-Host $keystorePassword -ForegroundColor White

Write-Host "`n🔐 ANDROID_KEY_PASSWORD:" -ForegroundColor Yellow
Write-Host $keyPassword -ForegroundColor White

Write-Host "`n🔐 ANDROID_KEY_ALIAS:" -ForegroundColor Yellow
Write-Host $keystoreAlias -ForegroundColor White

Write-Host "`n🔐 ANDROID_STORE_FILE:" -ForegroundColor Yellow
Write-Host $keystoreFile -ForegroundColor White

Write-Host "`n📝 Como configurar no GitHub:" -ForegroundColor Cyan
Write-Host "1. Acesse: https://github.com/endreodev/ConnectAcd/settings/secrets/actions" -ForegroundColor White
Write-Host "2. Clique em 'New repository secret'" -ForegroundColor White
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
    Write-Host "`n📋 Base64 copiado para a área de transferência!" -ForegroundColor Green
} catch {
    Write-Host "`n📋 Copie manualmente o Base64 mostrado acima" -ForegroundColor Yellow
}

Write-Host "`n✅ Setup concluído! Agora configure os secrets no GitHub." -ForegroundColor Green
Read-Host "`nPressione Enter para finalizar"