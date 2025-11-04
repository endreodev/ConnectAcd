# ConnectACD - Telnet Client
Um cliente Telnet moderno desenvolvido em Flutter para conex�es seguras de terminal.

## Funcionalidades

### 🔐 Gerenciamento de Conexões Telnet
- Cadastrar múltiplas conexões Telnet
- Editar e excluir conexões existentes
- Autenticação por usuário e senha
- Histórico de última conexão
- Porta padrão automática (Telnet: 23)
- TCP Keep-Alive para conexões estáveis

### 🖥️ Terminal Interativo
- Terminal completo com emulação xterm
- Suporte a comandos Telnet completos
- Interface de terminal responsiva
- Indicador de status de conexão
- Reconexão manual disponível

### 📱 Interface Moderna
- Design Material 3
- Lista de conexões organizadas
- Formulários intuitivos para configuração
- Temas escuros e claros

## Estrutura do Projeto

```
lib/
├── main.dart                 # Ponto de entrada da aplicação
├── models/
│   └── telnet_connection.dart   # Modelo de dados para conexões Telnet
├── providers/
│   └── connection_provider.dart # Gerenciamento de estado
├── screens/
│   ├── home_screen.dart      # Tela principal com lista de conexões
│   ├── add_connection_screen.dart # Formulário para criar/editar conexões
│   └── terminal_screen.dart  # Interface do terminal Telnet
├── services/
    ├── database_service.dart # Persistência local com SQLite
    ├── socket_config.dart    # Configuração TCP Keep-Alive
    └── telnet_service.dart   # Serviços de conexão Telnet
```

## Dependências Principais

- **xterm**: Emulador de terminal
- **provider**: Gerenciamento de estado
- **sqflite**: Banco de dados local
- **uuid**: Geração de IDs únicos

## Como usar

### 1. Adicionar uma Conexão Telnet

1. Na tela principal, toque no botão "+" 
2. Preencha os dados da conexão:
   - Nome da conexão
   - Host/IP do servidor
   - Porta (padrão: 23 para Telnet)
   - Usuário (opcional)
   - Senha (opcional)
3. Teste a conexão (opcional)
4. Salve a conexão

### 2. Conectar ao Servidor

1. Na tela principal, toque na conexão desejada
2. Aguarde a conexão ser estabelecida
3. Use o terminal normalmente
4. TCP Keep-Alive mantém a conexão estável

### 3. Gerenciar Conexões

- **Editar**: Toque no menu (⋮) ao lado da conexão → Editar
- **Excluir**: Toque no menu (⋮) ao lado da conexão → Excluir

## Recursos Técnicos

- ✅ Dados armazenados localmente (sem servidor externo)
- ✅ TCP Keep-Alive para conexões estáveis
- ✅ Suporte multiplataforma (Android, iOS, Windows, Linux, Web)
- ✅ Validação de formulários

## Requisitos do Sistema

- **Android**: API 21+ (Android 5.0+)
- **iOS**: iOS 12.0+
- **Windows**: Windows 10+
- **Linux**: Ubuntu 18.04+
- **Web**: Navegadores modernos
- **Conexão com internet** para conectar aos servidores Telnet

## Compilação

```bash
# Clonar o repositório
git clone <repo-url>
cd connect_baggio

# Instalar dependências
flutter pub get

# Executar em modo debug
flutter run

# Compilar para produção
flutter build apk --release  # Android
flutter build ios --release  # iOS
flutter build windows --release  # Windows
flutter build linux --release  # Linux
flutter build web --release  # Web
```

## Testes

```bash
# Executar testes unitários
flutter test

# Verificar análise estática
flutter analyze
```

## TCP Keep-Alive

O app implementa TCP Keep-Alive automaticamente para todas as conexões Telnet:
- **Idle Time**: 5 minutos
- **Probe Interval**: 1 minuto  
- **Probe Count**: 3 tentativas

## Licença

Este projeto é licenciado sob a MIT License.

## 📋 Notas da Versão

### v1.4.1+3 (14/10/2025) - Correções Definitivas Google Play Store
#### 🔧 Correções Críticas
- **✅ Version Code**: Incrementado para 3 para permitir atualizações no Google Play
- **✅ Bundle Configuration**: Configuração otimizada para evitar erros "não adiciona/remove pacotes"
- **✅ App Bundle Split**: Configuração específica para resolver problemas de divisão
- **✅ CI/CD Tags**: Corrigido problema de tags duplicadas no workflow
- **✅ Locale Config**: Adicionada geração automática de configuração de localização
- **✅ Resources Properties**: Criado arquivo para suporte a idiomas (en/pt)
- **✅ Gradle Build**: Resolvidos erros de locale e resources.properties

#### 🚀 Melhorias de Estabilidade
- **Bundle Optimization**: Configurações específicas para Google Play Store
- **Tag Management**: Workflow corrigido para lidar com tags existentes
- **Version Control**: Sistema robusto de versionamento sequencial
- **Error Prevention**: Configurações preventivas para evitar rejeições
- **Build Stability**: Resolvidos problemas de Gradle e NDK
- **Multi-language**: Suporte automático a idiomas por app

#### 📱 Funcionalidades Mantidas
- **R8/ProGuard**: Otimização completa com mapping file
- **Production Signing**: Assinatura de produção configurada
- **Cross-Platform**: Builds para Android e iOS
- **Google Play Ready**: Configuração completa para publicação

### v1.4.0+1 (14/10/2025) - Correções de Build e Release
#### 🔧 Correções Críticas
- **✅ AAB Build**: Corrigido problema de nome de arquivo AAB personalizado que causava falha no workflow
- **✅ Workflow Release**: Removida configuração `archivesBaseName` que gerava nomes inconsistentes
- **✅ Artifact Detection**: Workflow agora usa nomes padrão de arquivos (app-release.aab, app-release.apk)
- **✅ CI/CD Pipeline**: Corrigidos todos os problemas de download de artefatos
- **✅ R8/ProGuard**: Habilitado para otimização e geração de arquivo de mapping

#### 🚀 Melhorias de Estabilidade
- **Standard Naming**: Arquivos de build usam nomes padrão do Flutter/Android
- **Reliable Workflow**: Pipeline de CI/CD mais confiável e previsível
- **Error Handling**: Melhor detecção e tratamento de erros de build
- **Version Bump**: Incrementada para v1.4.0 para nova versão limpa
- **Code Optimization**: R8 habilitado para redução de tamanho (~20-30% menor)

#### 📱 Funcionalidades Mantidas
- **Google Play Store**: Configurações otimizadas para publicação
- **App Bundle**: Divisão inteligente por densidade e arquitetura
- **Production Signing**: Assinatura de produção configurada
- **Cross-Platform**: Builds para Android e iOS
- **Mapping File**: Arquivo de desofuscação para análise de crashes

### v1.3.0+4 (14/10/2025) - Correções Google Play Store
#### 🔧 Correções Críticas
- **✅ Google Play Store**: Resolvidos erros de publicação "não permite atualização" e "não adiciona/remove pacotes"
- **✅ App Bundle**: Configuração otimizada para divisão por densidade e arquitetura
- **✅ Version Code**: Incrementado para permitir atualizações no Google Play
- **✅ ProGuard**: Regras atualizadas para Flutter e plugins específicos
- **✅ CI/CD Release**: Corrigidos problemas de download de artefatos e geração de tags

#### 🚀 Melhorias de Build
- **Bundle Configuration**: Divisão inteligente por densidade de tela e arquitetura
- **NDK Support**: Suporte a arquiteturas ARM64, ARMv7 e x86_64
- **Production Signing**: Pipeline CI/CD com assinatura de produção configurada
- **Build Optimization**: Configurações específicas para App Store e Google Play
- **Artifact Management**: Verificação robusta de builds e retenção de 30 dias

#### 📱 Compatibilidade
- **Android**: App Bundle otimizado para Google Play Store
- **iOS**: IPA assinado para App Store (quando certificados configurados)
- **CI/CD**: GitHub Actions com builds automáticos e releases taggeados automaticamente

### v1.3.0+3 (27/09/2025) - Otimizações e Melhorias
#### 🔧 Melhorias Implementadas
- **✅ Tree-Shaking**: MaterialIcons reduzido de 1.6MB para 5.2KB (99.7% redução)
- **✅ APK Size**: Redução de 54.3MB para 51.7MB (~5% menor)
- **✅ Build Warnings**: Resolvidos warnings Java sobre source/target 8
- **✅ Dependencies**: Atualizadas todas as dependências para versões estáveis

#### 🚀 Funcionalidades
- **DataWedge Integration**: Suporte completo para scanners Zebra
- **Permission Management**: Sistema robusto de gerenciamento de permissões
- **TCP Keep-Alive**: Conexões mais estáveis com configuração otimizada
- **Multi-platform**: Suporte completo para Android, iOS, Windows, Linux e Web

#### 🔐 Segurança e Licenciamento
- **License Service**: Sistema de licença com validação temporal
- **Network Security**: Configuração de segurança de rede otimizada
- **Production Ready**: Builds assinados para distribuição em lojas

### v1.2.0 - Funcionalidades Base
#### 🎯 Recursos Principais
- **Telnet Client**: Cliente Telnet completo com terminal xterm
- **Connection Management**: Gerenciamento de múltiplas conexões
- **Local Storage**: Persistência local com SQLite
- **Material Design**: Interface moderna com Material 3
- **Cross-Platform**: Suporte nativo para todas as plataformas Flutter

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.



