# Script para criar Feature Graphic para Google Play
# Requer: ImageMagick instalado (https://imagemagick.org/script/download.php)

Write-Host "Criando Feature Graphic para ConnectACD..." -ForegroundColor Cyan

# Verificar se ImageMagick está instalado
try {
    $magickVersion = & magick -version 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "ImageMagick nao encontrado"
    }
} catch {
    Write-Host "ERRO: ImageMagick nao esta instalado!" -ForegroundColor Red
    Write-Host "Baixe em: https://imagemagick.org/script/download.php" -ForegroundColor Yellow
    Write-Host "Ou use o Canva: https://www.canva.com" -ForegroundColor Yellow
    exit 1
}

# Criar diretório de saída
$outputDir = "play_store_assets"
if (-not (Test-Path $outputDir)) {
    New-Item -ItemType Directory -Path $outputDir | Out-Null
}

# Criar Feature Graphic (1024x500)
Write-Host "Gerando feature_graphic.png..." -ForegroundColor Green

& magick -size 1024x500 `
    gradient:"#1a237e-#4a148c" `
    -fill white `
    -font Arial-Bold `
    -pointsize 80 `
    -gravity center `
    -annotate +0-50 "ConnectACD" `
    -pointsize 32 `
    -annotate +0+50 "Cliente Telnet Moderno" `
    "$outputDir\feature_graphic.png"

if ($LASTEXITCODE -eq 0) {
    Write-Host "SUCESSO: Feature Graphic criado!" -ForegroundColor Green
    Write-Host "Arquivo: $outputDir\feature_graphic.png" -ForegroundColor Cyan
    Write-Host "Tamanho: 1024x500 pixels" -ForegroundColor Gray
} else {
    Write-Host "ERRO: Falha ao criar imagem" -ForegroundColor Red
}

# Criar também ícones de alta resolução se necessário
Write-Host "`nDeseja criar ícone de alta resolucao? (512x512) (s/N)" -ForegroundColor Yellow
$createIcon = Read-Host

if ($createIcon -eq 's' -or $createIcon -eq 'S') {
    Write-Host "Gerando hi_res_icon.png..." -ForegroundColor Green
    
    & magick -size 512x512 `
        gradient:"#1a237e-#4a148c" `
        -fill white `
        -font Arial-Bold `
        -pointsize 120 `
        -gravity center `
        -annotate +0+0 "CA" `
        "$outputDir\hi_res_icon.png"
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "SUCESSO: Icone de alta resolucao criado!" -ForegroundColor Green
        Write-Host "Arquivo: $outputDir\hi_res_icon.png" -ForegroundColor Cyan
    }
}

Write-Host "`nCONCLUIDO! Arquivos criados em: $outputDir" -ForegroundColor Green
Write-Host "`nProximos passos:" -ForegroundColor Yellow
Write-Host "1. Revise as imagens criadas" -ForegroundColor White
Write-Host "2. Edite no Canva se quiser melhorar: https://www.canva.com" -ForegroundColor White
Write-Host "3. Faca upload no Google Play Console" -ForegroundColor White

# Abrir pasta de saída
Start-Process explorer.exe -ArgumentList $outputDir
