# Como Testar o DataWedge no Dispositivo Zebra

## Passo 1: Preparar o Dispositivo

1. Conecte o dispositivo Zebra ao computador via USB
2. Ative a depuração USB no dispositivo
3. Verifique a conexão: `adb devices`

## Passo 2: Compilar e Instalar

```powershell
# Limpar build anterior
flutter clean

# Compilar e instalar no debug
flutter run --release
```

## Passo 3: Iniciar Coleta de Logs

Em outro terminal PowerShell, execute:

```powershell
# Limpar logs antigos
adb logcat -c

# Monitorar logs do DataWedge
adb logcat | Select-String "DATAWEDGE|DataWedge|Flutter"
```

## Passo 4: Testar o Scanner

1. Abra o app ConnectACD
2. Entre em uma conexão terminal
3. **Observe os logs** - Deve aparecer:
   ```
   [DATAWEDGE] 🚀 Iniciando configuração...
   [DATAWEDGE] ✅ DataWedge disponível
   [DATAWEDGE] ✅ Configuração completa
   ```

4. **Escaneie um código de barras**
5. **Observe os logs** - Deve aparecer:
   ```
   [DATAWEDGE] 📞 Callback recebido: onScanResult
   [DATAWEDGE] 📦 Args: {data: 123456789, symbology: EAN13}
   [DATAWEDGE] 🔍 Código: "123456789"
   [DATAWEDGE] 📥 Processando: "123456789"
   [DATAWEDGE] ✅ Enviado
   ```

## O Que Verificar nos Logs

### ✅ Inicialização OK
Se aparecer:
```
[DATAWEDGE] 🚀 Iniciando configuração...
[DATAWEDGE] ✅ DataWedge disponível
[DATAWEDGE] ✅ Configuração completa
```
**Significa:** DataWedge está funcionando e configurado

### ❌ Erro na Inicialização
Se aparecer:
```
[DATAWEDGE] ❌ Erro: ...
```
**Problema:** DataWedge não disponível ou erro de comunicação
**Solução:** Verificar se é dispositivo Zebra e se DataWedge está instalado

### ⚠️ Método Desconhecido
Se aparecer ao escanear:
```
[DATAWEDGE] ⚠️ Método desconhecido: ...
```
**Problema:** DataWedge enviando método diferente de 'onScanResult'
**Solução:** Ajustar código para aceitar o método correto

### ❌ Nenhum Log ao Escanear
Se não aparecer NADA quando escanear:
**Problema:** DataWedge não está enviando dados para o app
**Soluções possíveis:**

#### Solução 1: Verificar Perfil DataWedge Manualmente
1. Abra o app **DataWedge** no dispositivo
2. Procure o perfil **ConnectacdProfile**
3. Verifique:
   - **Profile enabled:** ✅ ON
   - **Associated apps:** `com.ibyt.connect_acd` / `*`
   - **Barcode Input:** ✅ Enabled
   - **Intent Output:** ✅ Enabled
     - Intent action: `com.ibyt.connect_acd.SCAN`
     - Intent delivery: `Broadcast`
   - **Keystroke Output:** ❌ Disabled

#### Solução 2: Recriar Perfil
1. Delete o perfil **ConnectacdProfile** no app DataWedge
2. Feche o ConnectACD completamente
3. Reabra o ConnectACD
4. Perfil será recriado automaticamente

#### Solução 3: Usar Profile0 Temporariamente
1. Abra DataWedge
2. Vá em **Profile0** (perfil padrão)
3. Configure manualmente:
   - Associated apps: Adicione `com.ibyt.connect_acd`
   - Intent Output:
     - Enabled: ✅
     - Intent action: `com.ibyt.connect_acd.SCAN`
     - Intent category: `android.intent.category.DEFAULT`
     - Intent delivery: `2` (Broadcast)
   - Keystroke Output: ❌ Disabled

## Cenários de Teste

### Teste 1: Scanner Funcionando?
1. Abra qualquer app de texto (Notas, Gmail, etc)
2. Escaneie um código
3. **Deve aparecer o código no app**
   - ✅ Se sim: Scanner funciona, problema é no ConnectACD
   - ❌ Se não: Problema no scanner/DataWedge

### Teste 2: DataWedge Configurado?
1. Vá em Configurações → Apps → DataWedge
2. Verifique se está **Enabled**
3. Abra o app DataWedge
4. Verifique se há perfis criados

### Teste 3: Teclado Virtual
1. No terminal do ConnectACD
2. Clique no botão de teclado (ícone de teclado)
3. Digite uma tecla qualquer
4. **Deve enviar para o servidor**
   - ✅ Se sim: Conexão OK, problema só no scanner
   - ❌ Se não: Problema na conexão terminal

## Logs Esperados no Android (Lado Nativo)

```
DataWedge: Starting comprehensive DataWedge configuration
DataWedge: DataWedge enable intent sent
DataWedge: Profile creation intent sent: ConnectacdProfile
DataWedge: Configuring DataWedge profile: ConnectacdProfile
DataWedge: Intent output configured for: ConnectacdProfile
DataWedge: Keyboard output DISABLED for: ConnectacdProfile
DataWedge: SWITCHED TO PROFILE: ConnectacdProfile

// Ao escanear:
DataWedge: Broadcast received - Action: com.ibyt.connect_acd.SCAN
DataWedge: Available extras: ...
DataWedge: Custom SCAN action - Final Barcode: '123456789'
DataWedge: Sending to Flutter - Barcode: '123456789'
DataWedge: Data sent to Flutter successfully
```

## Coleta de Logs Completa

Para salvar todos os logs em arquivo:

```powershell
# Salvar logs em arquivo
adb logcat > logs_datawedge.txt

# Ou filtrado:
adb logcat | Select-String "DATAWEDGE|DataWedge|Flutter|ConnectACD" > logs_filtrados.txt
```

## Informações para Suporte

Se continuar não funcionando, colete e envie:

1. **Logs do Flutter** (comandos acima)
2. **Modelo do dispositivo Zebra**
3. **Versão do Android**
4. **Versão do DataWedge** (em Configurações → Apps → DataWedge)
5. **Screenshot das configurações do perfil ConnectacdProfile**
6. **O que aparece quando escaneia um código:**
   - No terminal do ConnectACD?
   - Nos logs?
   - Em outros apps?

## Teste Rápido no Dispositivo

Execute esse comando para testar se o broadcast está funcionando:

```bash
# Via ADB, simular um scan:
adb shell am broadcast -a com.ibyt.connect_acd.SCAN --es com.symbol.datawedge.data_string "TESTE123"
```

Se isso funcionar e mostrar "TESTE123" no terminal, significa que:
- ✅ O código Flutter está OK
- ✅ O BroadcastReceiver está OK
- ❌ O problema é na configuração do DataWedge real
