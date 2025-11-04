# Guia de Implementação - Política de Privacidade no Google Play Console

## 📋 Checklist para Google Play Console

### ✅ Política de Privacidade Criada
- [x] Documento completo criado (`PRIVACY_POLICY.md`)
- [x] Versão HTML criada (`privacy_policy.html`)
- [x] Conformidade com LGPD, GDPR e regulamentações internacionais
- [x] Linguagem clara e acessível

### 📱 Seções Obrigatórias Incluídas

#### ✅ Informações Básicas
- [x] Data de vigência e última atualização
- [x] Informações de contato da empresa
- [x] Descrição clara do app e suas funcionalidades

#### ✅ Coleta de Dados
- [x] Tipos de dados coletados (pessoais e não pessoais)
- [x] Métodos de coleta (automática vs fornecida pelo usuário)
- [x] **IMPORTANTE**: Declaração explícita do que NÃO coletamos

#### ✅ Uso de Dados
- [x] Finalidades específicas do processamento
- [x] Base legal para cada tipo de processamento
- [x] Compartilhamento com terceiros (declaramos que NÃO compartilhamos)

#### ✅ Segurança e Armazenamento
- [x] Medidas de segurança implementadas
- [x] Local de armazenamento (local no dispositivo)
- [x] Período de retenção de dados

#### ✅ Direitos do Usuário
- [x] Direitos sob LGPD/GDPR
- [x] Como exercer os direitos
- [x] Informações de contato para solicitações

#### ✅ Conformidade Legal
- [x] Menores de idade (13+ anos)
- [x] Transferências internacionais
- [x] Autoridades de controle

## 🌐 Publicação Online

### Passo 1: Hospedar a Política Online
Você precisa hospedar o arquivo `privacy_policy.html` em um servidor web acessível publicamente. Opções:

#### Opção A: GitHub Pages (Gratuito)
1. **Criar repositório público** no GitHub
2. **Upload do arquivo** `privacy_policy.html`
3. **Ativar GitHub Pages** nas configurações
4. **URL resultante**: `https://endreodev.github.io/connectacd-privacy/privacy_policy.html`

#### Opção B: Servidor Próprio
1. **Upload para seu servidor** web
2. **URL sugerida**: `https://www.ibyt.com.br/connectacd/privacy-policy`

#### Opção C: Serviços Gratuitos
- **Netlify**: Drag & drop do arquivo HTML
- **Vercel**: Deploy automático
- **Firebase Hosting**: Hospedagem gratuita

### Passo 2: Configurar no Google Play Console

#### Navegação no Console:
1. **Acesse** Google Play Console
2. **Selecione seu app** ConnectACD
3. **Vá para** "Conteúdo do app" → "Privacidade"
4. **Clique em** "Gerenciar"

#### Configurações Necessárias:

##### 1. URL da Política de Privacidade
```
https://[SEU_DOMINIO]/privacy_policy.html
```

##### 2. Formulário de Segurança de Dados
**Coleta de dados:**
- ✅ Sim, meu app coleta ou compartilha dados do usuário

**Tipos de dados coletados:**
- ✅ Informações pessoais → Outras informações
- ✅ Atividade do app → Interações do app
- ✅ Informações do app → Relatórios de falhas

**Finalidades:**
- ✅ Funcionalidade do app
- ✅ Analytics
- ✅ Personalização

**Compartilhamento:**
- ❌ NÃO compartilhamos dados com terceiros

**Segurança:**
- ✅ Dados são criptografados em trânsito
- ✅ Dados são criptografados em repouso
- ✅ Usuários podem solicitar exclusão

##### 3. Público-alvo
- ✅ Apenas adultos (13+ anos)
- ❌ Não direcionado para crianças

##### 4. Anúncios
- ❌ Não contém anúncios

## 📝 Declaração de Dados Específica para ConnectACD

### Dados que COLETAMOS:
```
1. Configurações de conexão Telnet (IP, porta, nome do host)
2. Preferências de interface do usuário
3. Dados de diagnóstico e logs de erro
4. Informações básicas do dispositivo (modelo, versão do OS)
5. Dados de licenciamento
```

### Dados que NÃO COLETAMOS:
```
1. Conteúdo das sessões de terminal
2. Comandos executados pelo usuário
3. Senhas ou credenciais de autenticação
4. Dados pessoais sensíveis
5. Localização geográfica
6. Contatos ou agenda
7. Fotos ou arquivos do dispositivo
```

## 🚨 Pontos Críticos para Aprovação

### 1. Consistência
- A política deve ser **100% consistente** com as declarações no Play Console
- Qualquer discrepância pode resultar em rejeição

### 2. Acessibilidade
- URL deve estar **sempre acessível**
- Política deve ser em **português claro**
- **Não usar pop-ups** ou bloqueios

### 3. Completude
- Cobrir **todos os tipos de dados** coletados
- Explicar **todas as finalidades** de uso
- Incluir **informações de contato** válidas

### 4. Atualização
- Manter política **sempre atualizada**
- Notificar usuários sobre **mudanças significativas**

## 📞 Informações de Contato Obrigatórias

### Para substituir no arquivo:
```
Email: privacy@ibyt.com.br
Telefone: (11) 99999-9999
Endereço: [Endereço completo da IBYT Software]
CNPJ: [CNPJ da empresa]
```

## 🔄 Próximos Passos

1. **[ ]** Revisar e personalizar informações de contato
2. **[ ]** Hospedar arquivo HTML online
3. **[ ]** Configurar no Google Play Console
4. **[ ]** Testar acessibilidade da URL
5. **[ ]** Submeter app para revisão
6. **[ ]** Monitorar aprovação

## ⚖️ Disclaimer Legal

Esta política foi elaborada com base nas melhores práticas e regulamentações atuais, mas recomenda-se:

- **Revisão jurídica** antes da implementação
- **Consultoria especializada** em proteção de dados
- **Atualizações regulares** conforme mudanças na legislação

---

**Data de criação**: 4 de novembro de 2025  
**Versão**: 1.0  
**Status**: Pronto para implementação