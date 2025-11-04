# 📋 Arquivo de Mapping (Desofuscação) - Google Play Console

## ❗ Importante para Resolução de Crashes

O **arquivo de mapping** (`mapping.txt`) é essencial para análise de crashes e ANRs no Google Play Console quando o código está ofuscado com R8/ProGuard.

## 🔧 O que foi configurado

### 1. **R8/ProGuard Habilitado**
```kotlin
// build.gradle.kts
buildTypes {
    release {
        isMinifyEnabled = true      // Habilita R8/ProGuard  
        isShrinkResources = true    // Remove recursos não utilizados
        isObfuscate = true          // Ofusca o código
        proguardFiles(...)          // Aplica regras de ofuscação
    }
}
```

### 2. **Arquivo de Mapping Gerado**
- **Localização**: `build/app/outputs/mapping/release/mapping.txt`
- **Função**: Mapeia código ofuscado para código original
- **Uso**: Upload no Google Play Console para desofuscação

### 3. **CI/CD Configurado**
- ✅ Arquivo de mapping incluído nos artefatos do GitHub Actions
- ✅ Upload automático no GitHub Release
- ✅ Retenção de 90 dias (mais tempo que APK/AAB)

## 📱 Como Resolver o Aviso do Google Play Console

### Passo 1: Download do Arquivo
1. Vá no **GitHub Release** mais recente
2. Baixe o arquivo `mapping.txt`

### Passo 2: Upload no Google Play Console
1. Acesse [Google Play Console](https://play.google.com/console)
2. Selecione seu app **Connect Baggio**
3. Vá em **Versões** → **App Bundle Explorer**
4. Encontre a versão **v1.4.0+1**
5. Clique em **Downloads** → **Fazer upload do arquivo de desofuscação**
6. Faça upload do arquivo `mapping.txt`

### Passo 3: Verificação
- ✅ O aviso sobre arquivo de desofuscação deve desaparecer
- ✅ Crashes futuros serão exibidos com código desofuscado
- ✅ Análise de ANRs será mais precisa

## 🚀 Benefícios da Ofuscação

### Tamanho Reduzido
- **Code Shrinking**: Remove código não utilizado
- **Resource Shrinking**: Remove recursos não utilizados  
- **APK menor**: Tamanho reduzido para download

### Segurança
- **Code Obfuscation**: Dificulta engenharia reversa
- **Renaming**: Classes/métodos recebem nomes genéricos
- **Protection**: Protege lógica de negócio

### Performance
- **Optimization**: R8 otimiza bytecode
- **Dead Code Elimination**: Remove código morto
- **Better Runtime**: Melhor performance em runtime

## 📋 Próximas Versões

Para futuras versões:
1. ✅ **Arquivo de mapping será gerado automaticamente**
2. ✅ **Incluído nos releases do GitHub**
3. ✅ **Upload manual no Google Play Console**
4. ✅ **Aviso de desofuscação não aparecerá mais**

## 🔍 Troubleshooting

Se o arquivo de mapping não for gerado:
1. Verifique se `isMinifyEnabled = true`
2. Confirme que o build é `release` (não debug)
3. Check os logs do build para erros do ProGuard
4. Verifique se as regras do ProGuard estão corretas

---
**Configurado em**: v1.4.0+1  
**R8/ProGuard**: Habilitado  
**Mapping File**: Gerado automaticamente