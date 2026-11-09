# Supabase — banco, acesso, ingestão e manutenção | Sensora

**Escopo:** instalação Horta das Flores, funcionalidades até v7.6. A base real deve ser inspecionada antes de executar migrações ou exclusões. O SQL Editor executa operações com privilégio elevado; suas consultas **não validam RLS**.

## 1. Inventário das tabelas

| Tabela | Função | Ciclo de vida |
|---|---|---|
| `auth.users` | Identidade humana e login | Conta pessoal, excluída pelo fluxo correto de conta |
| `profiles` | Metadados pessoais | Vinculada à conta humana |
| `rooms` | Ambientes lógicos | Horta das Flores deve ser a sala única; não pertence ao ciclo de vida da conta |
| `devices` | Identidade lógica da ESP32, `mqtt_prefix`, sala, status | Preservar na troca de placa e exclusão de conta |
| `sensors` | Metadados dos sensores: unidade, `sensor_type`, `telemetry_key`, `topic_suffix` | Preservar séries e metadados por tipo |
| `sensor_readings` | Valor, tipo e data/hora da leitura persistida | Histórico operacional; sujeito à política de retenção |
| `device_access` | `user_id` + `device_id` + `role` (`viewer`, `manager`) | Conceder/revogar sem mudar o device |
| `mqtt_app_credentials` | Credenciais EMQX criptografadas por conta do app | Pessoais; removidas na exclusão da conta |
| `mqtt_revocation_queue` | Fila para limpar credenciais MQTT externamente | Deve sobreviver à exclusão de conta |
| `platform_admins` | Autorização administrativa global | Independente de `device_access` |
| `reservoir_configs` | Forma e dimensões internas, referenciada por `device_id` | Não é conta humana; útil enquanto o reservatório/device existir |

`devices.owner_id`, `rooms.owner_id` e referências legadas podem ser `NULL`. **Não conferem permissão** sem uma linha correspondente em `device_access`.

## 2. Ambiente e identidade MQTT

```text
Horta das Flores                     rooms.slug=horta-das-flores
  ESP32 Temp&Humi                    devices.mqtt_prefix=horta-das-flores/sensor-temperatura
    temperature (°C)                sensors.telemetry_key=temperature
    humidity (%)                    sensors.telemetry_key=humidity
  ESP32 Ultrason                     devices.mqtt_prefix=horta-das-flores/sensor-ultrason
    distance (cm)                   sensors.telemetry_key=distance [confirmar payload real]
```

O `mqtt_prefix` é o caminho MQTT **sem** o sufixo final (`/telemetria`, `/umidade` etc). Não confunda com username EMQX, nome amigável do device, sala ou `topic_suffix`.

Para verificar a configuração real, sem alterar dados:

```sql
SELECT d.id, d.name, d.mqtt_prefix, d.is_active,
       r.name AS room, r.slug
FROM public.devices d
LEFT JOIN public.rooms r ON r.id = d.room_id
ORDER BY d.mqtt_prefix;

SELECT d.mqtt_prefix, s.sensor_type, s.display_name, s.unit,
       s.topic_suffix, s.telemetry_key, s.is_active
FROM public.sensors s JOIN public.devices d ON d.id = s.device_id
ORDER BY d.mqtt_prefix, s.sort_order;
```

## 3. Autorização e RLS

- `viewer`: lê apenas catálogo, sensores, histórico e configuração de reservatório do device autorizado.
- `manager`: mesma leitura e capacidade de salvar `reservoir_configs`; provisionamento administrativo de sensores via função protegida **não equivale** a liberar token administrativo no app.
- `platform_admin`: pode abrir Administração e usar `platform-access-admin` com JWT; não é automaticamente `manager` de todas as ESP32.
- RLS sobre `rooms`, `devices`, `sensors`, `sensor_readings` é condicionada ao acesso do usuário em `device_access`.
- MQTT tem outro controle: EMQX `Authorization`. Grant/revoke no banco **não altera** ACL externa automaticamente.

Verifique uma conta real entrando como ela no aplicativo; o SQL Editor não simula permissões de usuário final.

## 4. Edge Functions e autenticação

| Function | Verify JWT | Proteção / finalidade |
|---|---|---|
| `sensor-ingest` | OFF | `x-sensora-ingest-key`; recebe HTTP POST da Rule do EMQX |
| `device-admin-provision` | OFF | `x-sensora-provision-key`; registra device e sensores; concede `manager` ao `owner_id` inicial |
| `mqtt-admin-provision` | OFF | `x-sensora-provision-key`; salva credencial MQTT pessoal criptografada, sem prefixo obrigatório |
| `device-access-admin` | OFF | `x-sensora-provision-key`; grant/revoke por device |
| `mqtt-session` | ON | Sessão Auth; entrega configuração MQTT autorizada ao app |
| `delete-account` | ON | Fluxo de autoexclusão, preserva histórico e devices |
| `platform-access-admin` | ON | JWT + presença em `platform_admins`; gerência global de acessos |

A função implantada `sensor-ingest` precisa aceitar prefixos com **dois segmentos** como `horta-das-flores/sensor-ultrason`, extraindo tudo que antecede `/telemetria`. A versão preparada na migração v7.5.3 faz isso. Não substitua a função instalada por uma cópia mais antiga.

**Segredos:** armazenar apenas em secrets server-side. O app não inclui `SENSORA_INGEST_KEY`, `SENSORA_PROVISION_KEY`, service-role ou master key de criptografia. `Verify JWT OFF` não dispensa autenticação de segredo implementada na função.

## 5. Histórico e sensores

A Rule EMQX encaminha mensagens em `horta-das-flores/+/telemetria` usando HTTP Body `${.}`. O backend consulta o `mqtt_prefix` do device, as definições `sensors` e grava os campos reconhecidos em `sensor_readings`.

```sql
SELECT d.name, d.mqtt_prefix, sr.sensor_type, sr.value, sr.measured_at
FROM public.sensor_readings sr
JOIN public.devices d ON d.id = sr.device_id
WHERE d.mqtt_prefix = 'horta-das-flores/sensor-ultrason'
ORDER BY sr.measured_at DESC
LIMIT 30;
```

A ausência de leitura não significa que a ESP32 foi apagada: pode haver firmware desligado, falta de `Publish`, Rule não acionada, erro HTTP, campo JSON divergente, `is_active=false` ou problema de rede.

No Sensora, os gráficos exibem as janelas 1h, 6h, 24h, 7d e 30d; lacunas temporais **não são interpoladas**. A implementação histórica possui retenção de cerca de 90 dias para leituras brutas; confirme no cron e na política real antes de comunicar prazos de armazenamento.

## 6. Configuração do reservatório

A tabela `reservoir_configs` existe a partir do SQL v7.6 `01_reservoir_configs.sql` e armazena:

```text
device_id (PK/FK)
shape (rectangular / verticalCylinder / cone / truncatedCone)
height_cm, sensor_to_bottom_cm
width_cm, length_cm, diameter_cm
bottom_diameter_cm, top_diameter_cm, cone_tip_up
updated_at
```

Somente contas `manager` desse dispositivo podem criar/atualizar por meio da RLS; `viewer` pode ler. O cálculo atual do volume é feito **na tela Flutter**, usando média de no mínimo 10 leituras válidas dos últimos 15 segundos. As leituras brutas permanecem armazenadas; não há uma série histórica persistente de volume estimado nesta implementação.

**Consulta segura de estado:**

```sql
SELECT d.name, d.mqtt_prefix, rc.shape, rc.height_cm,
       rc.sensor_to_bottom_cm, rc.updated_at
FROM public.devices d
LEFT JOIN public.reservoir_configs rc ON rc.device_id = d.id
WHERE d.mqtt_prefix = 'horta-das-flores/sensor-ultrason';
```

## 7. Mudar nomes, tópicos e desativar

**Nome visual:** atualizar somente `devices.name` por `id` conferido; não muda a MQTT nem histórico.

**Tópico:** preparar firmware, Rule, EMQX ACL e backend *antes* de alterar `devices.mqtt_prefix`; para trocar o `topic_suffix` de um sensor, verificar se o valor publicado é número simples ou JSON, e se `telemetry_key` corresponde. Mudanças em nome não exigem troca de tópico.

**Desativar sem apagar histórico:** marcar `devices.is_active=false` ou `sensors.is_active=false` (conforme objetivo), bloquear `Publish` físico no EMQX e desconectar clientes. O backend conhecido não ingere dispositivos inativos; isso **não apaga** as leituras anteriores. A reativação exige restaurar hardware e ACLs corretamente.

**Excluir definitivamente:** documentado no [Onboarding](ONBOARDING_USUARIOS_DISPOSITIVOS_SENSORES.md), sempre após exportação/backup e inspeção por `device_id`. Evite apagar históricos para corrigir apenas uma credencial MQTT errada.

## 8. Contas, exclusão e revogação

A exclusão de conta via `delete-account` deve remover suas credenciais MQTT pessoais, perfil, autorizações e sessão, mas preservar o device, os sensores e as leituras. Após a exclusão, **limpe manualmente** o usuário/suas ACLs no EMQX e marque as tarefas da `mqtt_revocation_queue` conforme o procedimento operacional.

Revogar `device_access` não apaga uma conta e **não corta automaticamente** uma sessão MQTT existente. É necessário atualizar as regras EMQX e desconectar clientes.

## 9. Verificações finais

```sql
-- Acessos por ESP32
SELECT d.mqtt_prefix, da.user_id, da.role
FROM public.device_access da JOIN public.devices d ON d.id = da.device_id
ORDER BY d.mqtt_prefix, da.user_id;

-- Quantidade de leituras por sensor e device
SELECT d.mqtt_prefix, sr.sensor_type, count(*) AS total,
       max(sr.measured_at) AS ultima_leitura
FROM public.sensor_readings sr JOIN public.devices d ON d.id = sr.device_id
GROUP BY d.mqtt_prefix, sr.sensor_type ORDER BY d.mqtt_prefix;

-- Estado das salas
SELECT r.id, r.name, r.slug, count(d.id) AS devices
FROM public.rooms r LEFT JOIN public.devices d ON d.room_id = r.id
GROUP BY r.id, r.name, r.slug ORDER BY r.slug;
```

Documentos relacionados: [Onboarding](ONBOARDING_USUARIOS_DISPOSITIVOS_SENSORES.md), [EMQX](EMQX_MQTT.md), [Reservatório](RESERVATORIO_E_VOLUME.md) e [Diagnóstico](OPERACOES_MANUTENCAO_E_DIAGNOSTICO.md).
