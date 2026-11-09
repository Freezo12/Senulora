# Operações, manutenção e diagnóstico — Sensora / Horta das Flores

Manual rápido de continuidade operacional para dispositivos, contas, MQTT, Edge Functions, gráfico, reservatório e Flutter Android. **Prefira desativar ou trocar, em vez de excluir fisicamente dados históricos.**

## 1. Rotina mínima de operação

| Frequência sugerida | Conferência | Ação em caso de falha |
|---|---|---|
| Ao instalar/trocar ESP32 | Tópico correto, credencial individual, ACL, Rule, timestamp, payload JSON, `sensor_readings` | Corrigir dispositivo/EMQX/Edge Function antes de cadastrar mais sensores |
| Após grant/revoke de conta | `device_access` e ACL Subscribe correspondentes; desconectar sessão MQTT no revoke | Ajustar ambos os lados |
| Antes de release | `flutter analyze`, `flutter test`, login, 1h/6h/24h/7d/30d, Admin, exclusão de conta, reservatório | Regredir alteração isolada; não apagar banco |
| Periodicamente | Cron de retenção de leituras; logs `sensor-ingest`, falhas HTTP; `mqtt_revocation_queue` | Investigar e documentar resolução |
| Após mudar geometria do tanque | Validar medidas internas e valor conhecido de nível/volume | Recalibrar; volume é estimativa |

## 2. Identifique o caminho da falha

```text
ESP32 publica?          EMQX Authentication/Authorization, cliente MQTT
        ↓
A Rule reconheceu?       horta-das-flores/+/telemetria
        ↓
POST teve sucesso?       HTTP Action + sensor-ingest Logs + chave ingestão
        ↓
Leituras no banco?       sensor_readings filtrada por devices.mqtt_prefix
        ↓
Usuário tem acesso?      device_access + RLS por conta real
        ↓
Valor ao vivo funciona?  ACL Subscribe do username MQTT do aplicativo
        ↓
Volume aparece?          10 leituras válidas / 15 s + reservoir_configs
```

Se o histórico funciona e o MQTT ao vivo não, verifique a assinatura/ACL do app. Se o MQTT funciona mas o histórico está vazio, verifique Rule HTTP e `sensor-ingest`. Se ambos estão vazios, verifique firmware, autenticação, tópico e conexão física.

## 3. SQL somente leitura

```sql
-- Dispositivos, salas, estado
SELECT d.id, d.name, d.mqtt_prefix, d.is_active,
       r.name AS room_name, r.slug
FROM public.devices d LEFT JOIN public.rooms r ON r.id=d.room_id
ORDER BY d.mqtt_prefix;

-- Qualidade/atualidade das leituras gravadas
SELECT d.name, d.mqtt_prefix, sr.sensor_type,
       count(*) AS quantidade, max(sr.measured_at) AS ultima_leitura
FROM public.sensor_readings sr
JOIN public.devices d ON d.id=sr.device_id
GROUP BY d.name, d.mqtt_prefix, sr.sensor_type
ORDER BY d.mqtt_prefix, sr.sensor_type;

-- Permissões de contas
SELECT d.name, da.user_id, da.role
FROM public.device_access da JOIN public.devices d ON d.id=da.device_id
ORDER BY d.name, da.user_id;

-- Sala única esperada
SELECT r.id, r.name, r.slug, count(d.id) AS dispositivos
FROM public.rooms r LEFT JOIN public.devices d ON d.room_id=r.id
GROUP BY r.id, r.name, r.slug ORDER BY r.name;
```

Todos os exemplos anteriores podem ser executados sem alterar dados.

## 4. Sintomas frequentes

### `Connection reset by peer` / `FunctionsFetchException status: 0`

Indica perda/interrupção de conexão HTTP/TCP com Supabase antes de uma resposta HTTP normal; não significa que a ESP32 esteja desligada ou que a RLS negou acesso. Compare a conexão do emulador com a do Windows e teste outra rede. Acesso à URL base do Supabase pode retornar `requested path is invalid` (o domínio respondeu), e um `401 UNAUTHORIZED_MISSING_API_KEY` ao acessar REST sem chave é esperado em um teste simples de conectividade.

Exemplo PowerShell:

```powershell
Test-NetConnection zagsfawrizzwxmxiehpf.supabase.co -Port 443
curl.exe -I --max-time 15 https://zagsfawrizzwxmxiehpf.supabase.co/rest/v1/
```

Uma resposta 401 não deve ser “corrigida” colocando chaves secretas no terminal para teste. Registre rede, endpoint, horário e erro; considere hotspot/VPN, proxy e cliente HTTP. Evite reconfigurar RLS ou apagar dados sem evidência.

### `flutter` não reconhecido no PowerShell

Verifique SDK/Path; no computador original o comando `flutter` funcionava pela instalação local. No computador novo foi usado `C:\flutter\bin\flutter.bat`; não deduza que o mesmo caminho exista em todas as máquinas.

### Emulador falha com `Running multiple emulators with the same AVD`

Já existe instância do mesmo AVD ou processo residual. Use `adb devices -l`; selecione o dispositivo existente ou encerre o processo travado antes de iniciar outra instância. Não use `Wipe Data` como primeira medida.

### Flutter inicia `Windows desktop` em vez de Android

No Android Studio selecione um AVD Android na barra superior e use a configuração Flutter para `lib/main.dart`, com `Additional run args = --dart-define-from-file=env/prod.json`.

### Letras `PerÃ­odos` / `histÃ³rico`

É texto UTF-8 interpretado/gravado como outra codificação durante patches. Abra os arquivos Dart como UTF-8 e use scripts que gravem explicitamente UTF-8 sem BOM; não altere dados do banco. A correção visual anterior foi v7.6.2.

### `RIGHT OVERFLOWED BY ... PIXELS` na Administração

Prefixos MQTT longos exigem seletor adaptável, `Expanded`/`ellipsis` e largura disponível. Não encurte tópicos para resolver problema de layout. Correção de UI discutida na v7.6.2.

### Teclado cobre campos da configuração do reservatório

Patch v7.6.3 adapta `reservoir_page.dart`: `Scaffold.resizeToAvoidBottomInset`, padding inferior da lista e rolagem ao campo focado. Não muda Supabase ou EMQX. Após instalação, teste todos os formatos e campos no emulador.

### Gráfico do ultrassom vazio

Verifique se `distance` existe em `sensor_readings`, se `telemetry_key` coincide com o payload, se o período escolhido contém leituras e se as consultas Auth/RLS estão autorizadas. A tela pode estar vazia enquanto a ESP32 física está fora de operação.

### Reservatório mostra `Aguardando medições suficientes`

Confirme a geometria configurada e a frequência de **10 leituras aceitas em 15 s**. Uma mensagem a cada 10, 30 ou 60 s não serve à média exigida. Não fabrique dados nem use distâncias de outro device.

## 5. Procedimentos de manutenção

**Trocar placa sem perder histórico:** mantenha `devices.id`, `mqtt_prefix`, sensors/leituras e a geometria se as medidas continuarem válidas. Crie credencial MQTT física nova, revogue a antiga e confirme formato do payload, calibração e taxa de amostragem.

**Parar temporariamente:** `devices.is_active=false` preserva histórico, mas não corta autenticação no broker; desligue o hardware e remova seu Publish/encerre sessões no EMQX quando necessário.

**Revogar usuário:** retire `device_access` no Supabase e a ACL `Subscribe` no EMQX; desconecte sessões. Usuário ainda pode ter acesso a outros devices.

**Excluir conta:** use o fluxo correto `delete-account`, preserve dados operacionais e revise `mqtt_revocation_queue`/ACLs. Não exclua `auth.users` diretamente sem seguir o procedimento completo.

**Excluir device permanentemente:** exporte histórico, inspecione IDs e dependências, desconecte hardware e solicite aprovação; use script transacional revisado pelo responsável. Ver [Onboarding](ONBOARDING_USUARIOS_DISPOSITIVOS_SENSORES.md).

## 6. Organização do projeto e backups

```text
sensora_flutter_starter/
  sensora_app/                 # único projeto Flutter ativo
  docs/                        # documentação oficial
  archive/backups/             # cópias antes de patches
  releases/                    # artefatos de release versionados
  archive/                     # patches antigos e investigações
```

Nunca sobrescreva `sensora_app` com um projeto vazio nem trate `sensora_v7_6_reservatorio` como segundo aplicativo. Antes de qualquer patch, faça cópia dos arquivos afetados. Depois rode `flutter analyze` e `flutter test`; um aviso residual pode parar scripts que exigem código limpo.

## 7. Segurança

Não armazenar/exportar tokens, senhas Wi-Fi/MQTT, API keys secretas, `SENSORA_INGEST_KEY`, `SENSORA_PROVISION_KEY` ou master keys de criptografia em capturas/logs. `env/prod.json` deve conter apenas URL e chave Supabase **publicável** e outras configurações não secretas de compilação.

Consultar [Arquitetura](ARQUITETURA.md), [Supabase](SUPABASE.md), [EMQX](EMQX_MQTT.md) e [Checklist](RELEASE_CHECKLIST.md).
