# Script para obter os valores dos GitHub Secrets
# Após criar o keystore manualmente

Write-Host "`nEXTRAINDO INFORMACOES PARA GITHUB SECRETS" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan

# Configurações (ajuste conforme necessário)
$keystoreFile = "connect-acd-release.jks"
$keystoreAlias = "connect-acd"

# Verificar se o keystore existe
if (-not (Test-Path $keystoreFile)) {
    Write-Host "`nERRO: Keystore nao encontrado: $keystoreFile" -ForegroundColor Red
    Write-Host "Certifique-se de que o arquivo esta na pasta atual." -ForegroundColor Yellow
    exit 1
}

Write-Host "`nKeystore encontrado: $keystoreFile" -ForegroundColor Green

# Solicitar senhas
$keystorePassword = Read-Host -Prompt "`nInforme a senha do keystore" -AsSecureString
$keystorePasswordPlain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($keystorePassword))

$keyPassword = Read-Host -Prompt "Informe a senha da chave (Enter se for a mesma do keystore)" -AsSecureString
$keyPasswordPlain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($keyPassword))

if ([string]::IsNullOrWhiteSpace($keyPasswordPlain)) {
    $keyPasswordPlain = $keystorePasswordPlain
    Write-Host "Usando a mesma senha para a chave." -ForegroundColor Gray
}

# Converter keystore para Base64
Write-Host "`nConvertendo keystore para Base64..." -ForegroundColor Green
try {
    $keystoreBytes = [System.IO.File]::ReadAllBytes((Resolve-Path $keystoreFile))
    $keystoreBase64 = [System.Convert]::ToBase64String($keystoreBytes)
    Write-Host "SUCESSO: Conversao concluida!" -ForegroundColor Green
} catch {
    Write-Host "ERRO: Falha ao converter: $_" -ForegroundColor Red
    exit 1
}

# Mover keystore para android/app se ainda não estiver lá
$targetPath = "android\app\$keystoreFile"
if (-not (Test-Path $targetPath)) {
    Write-Host "`nMovendo keystore para android/app..." -ForegroundColor Green
    if (-not (Test-Path "android\app")) {
        New-Item -ItemType Directory -Path "android\app" -Force | Out-Null
    }
    Move-Item $keystoreFile $targetPath -Force
    Write-Host "SUCESSO: Keystore movido para $targetPath" -ForegroundColor Green
} else {
    Write-Host "`nKeystore ja esta em $targetPath" -ForegroundColor Gray
}

# Criar key.properties local
Write-Host "`nCriando arquivo key.properties..." -ForegroundColor Green
$keyPropertiesContent = @"
storePassword=$keystorePasswordPlain
keyPassword=$keyPasswordPlain
keyAlias=$keystoreAlias
storeFile=$keystoreFile
"@

try {
    $keyPropertiesContent | Out-File -FilePath "android\key.properties" -Encoding UTF8
    Write-Host "SUCESSO: Arquivo android/key.properties criado!" -ForegroundColor Green
} catch {
    Write-Host "ERRO: Falha ao criar key.properties: $_" -ForegroundColor Red
}

# Mostrar informações para GitHub
Write-Host "`n" -NoNewline
Write-Host "========================================" -ForegroundColor Green
Write-Host "SECRETS PARA CONFIGURAR NO GITHUB" -ForegroundColor Green -BackgroundColor Black
Write-Host "========================================" -ForegroundColor Green

Write-Host "`nPasso 1: Acesse o GitHub" -ForegroundColor Yellow
Write-Host "https://github.com/endreodev/ConnectAcd/settings/secrets/actions" -ForegroundColor Blue

Write-Host "`nPasso 2: Adicione os seguintes secrets:" -ForegroundColor Yellow
Write-Host "========================================" -ForegroundColor Cyan

Write-Host "`n1. ANDROID_KEYSTORE_BASE64" -ForegroundColor White
Write-Host "   Valor:" -ForegroundColor Gray
Write-Host $keystoreBase64 -ForegroundColor Cyan

Write-Host "`n2. ANDROID_KEYSTORE_PASSWORD" -ForegroundColor White
Write-Host "   Valor:" -ForegroundColor Gray
Write-Host $keystorePasswordPlain -ForegroundColor Cyan

Write-Host "`n3. ANDROID_KEY_PASSWORD" -ForegroundColor White
Write-Host "   Valor:" -ForegroundColor Gray
Write-Host $keyPasswordPlain -ForegroundColor Cyan

Write-Host "`n4. ANDROID_KEY_ALIAS" -ForegroundColor White
Write-Host "   Valor:" -ForegroundColor Gray
Write-Host $keystoreAlias -ForegroundColor Cyan

Write-Host "`n5. ANDROID_STORE_FILE" -ForegroundColor White
Write-Host "   Valor:" -ForegroundColor Gray
Write-Host $keystoreFile -ForegroundColor Cyan

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "COMO ADICIONAR NO GITHUB:" -ForegroundColor Yellow
Write-Host "1. Clique em 'New repository secret'" -ForegroundColor White
Write-Host "2. Digite o nome (ex: ANDROID_KEYSTORE_BASE64)" -ForegroundColor White
Write-Host "3. Cole o valor correspondente" -ForegroundColor White
Write-Host "4. Clique em 'Add secret'" -ForegroundColor White
Write-Host "5. Repita para todos os 5 secrets" -ForegroundColor White

Write-Host "`n========================================" -ForegroundColor Red
Write-Host "IMPORTANTE - BACKUP E SEGURANCA:" -ForegroundColor Red -BackgroundColor Black
Write-Host "========================================" -ForegroundColor Red
Write-Host "- Keystore salvo em: $targetPath" -ForegroundColor Yellow
Write-Host "- FACA BACKUP do keystore em local seguro!" -ForegroundColor Yellow
Write-Host "- NUNCA commite o arquivo .jks ou key.properties" -ForegroundColor Yellow
Write-Host "- Guarde essas senhas em local seguro" -ForegroundColor Yellow
Write-Host "- Se perder o keystore, nao podera atualizar o app na Play Store!" -ForegroundColor Red

# Copiar Base64 para clipboard
try {
    $keystoreBase64 | Set-Clipboard
    Write-Host "`nSUCESSO: Base64 copiado para area de transferencia!" -ForegroundColor Green
    Write-Host "Cole diretamente no GitHub ao criar o secret ANDROID_KEYSTORE_BASE64" -ForegroundColor Gray
} catch {
    Write-Host "`nINFO: Copie manualmente o Base64 mostrado acima" -ForegroundColor Yellow
}

Write-Host "`nConcluido! Pressione Enter para finalizar" -ForegroundColor Green
Read-Host
