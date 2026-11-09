# Migração MQTT — padrão Horta das Flores

## 1. Padrão final de tópicos

```text
horta-das-flores/{identificador-unico-do-dispositivo}/{tipo-de-dado}
```

Tópicos ativos planejados:

```text
horta-das-flores/sensor-temperatura/temperatura
horta-das-flores/sensor-temperatura/umidade
horta-das-flores/sensor-temperatura/telemetria
horta-das-flores/sensor-ultrason/telemetria
```

O `mqtt_prefix` de cada registro `devices` corresponde aos **dois primeiros segmentos**. O terceiro é sufixo de publicação. Username EMQX não tem relação obrigatória com o prefixo. Nunca renomeie um tópico apenas no Supabase enquanto a ESP32 continua publicando o antigo.

## 2. Diferença entre antigo e novo

| Item | Legado | Atual |
|---|---|---|
| Temperatura | `quarto/temperatura` | `horta-das-flores/sensor-temperatura/temperatura` |
| Umidade | `quarto/umidade` | `horta-das-flores/sensor-temperatura/umidade` |
| Telemetria Temp&Humi | `quarto/telemetria` | `horta-das-flores/sensor-temperatura/telemetria` |
| Telemetria Ultrason | — | `horta-das-flores/sensor-ultrason/telemetria` |

Histórico no banco está ligado a `device_id`/sensor, portanto a alteração **controlada** do `mqtt_prefix` não precisa apagar leituras.

## 3. Ordem segura de migração

1. **Backup:** exporte identificadores `devices.id`, sensores, ACLs e cópia das Edge Functions antes de mudar.
2. **Backend:** confirme deploy das funções v7.5.3 `sensor-ingest` e `device-admin-provision` (aceitam `mqtt_prefix` contendo `/`), preservando secrets.
3. **Rule EMQX:** durante migração, selecione temporariamente ambos os formatos: `SELECT * FROM "+/telemetria", "horta-das-flores/+/telemetria"`. Quando **todos** os devices estiverem migrados, use somente o padrão novo.
4. **HTTP Action:** POST para `/functions/v1/sensor-ingest` com header `x-sensora-ingest-key`; Body `${.}`. Não use corpo fixo de `temperature` e `humidity`, pois o ultrassom pode publicar somente `distance`.
5. **ACL EMQX:** antes de mudar firmware, adicione `Publish` da ESP32 física e `Subscribe` da credencial de app aos novos tópicos. Não permita `#` geral.
6. **Firmware:** ajuste os tópicos reais em cada ESP32, ou confirme com o dono do hardware o que está sendo enviado.
7. **Supabase:** após confirmar recebimento, sincronize `devices.mqtt_prefix` com o novo prefixo sem criar outro device; preserve `devices.id`.
8. **Validação:** confira histórico por `sensor_readings`, valores ao vivo com a conta autorizada e Edge Function Logs; remova ACLs/regras antigas só após testes completos.

**Nota:** na conversa recente, a primeira ESP32 foi informada como já publicando no padrão `horta-das-flores`; isso deve ser conferido no painel MQTT real antes de remover compatibilidade com `quarto`.

## 4. Consultas de verificação

```sql
SELECT id, name, mqtt_prefix, is_active
FROM public.devices ORDER BY mqtt_prefix;

SELECT d.mqtt_prefix, s.sensor_type, s.topic_suffix, s.telemetry_key
FROM public.sensors s JOIN public.devices d ON d.id = s.device_id
ORDER BY d.mqtt_prefix, s.sort_order;

SELECT d.mqtt_prefix, sr.sensor_type, sr.value, sr.measured_at
FROM public.sensor_readings sr JOIN public.devices d ON d.id = sr.device_id
WHERE d.mqtt_prefix LIKE 'horta-das-flores/%'
ORDER BY sr.measured_at DESC LIMIT 30;
```

## 5. Exemplo de atualização **somente após verificar** o registro

```sql
BEGIN;
UPDATE public.devices
SET mqtt_prefix = 'horta-das-flores/sensor-temperatura'
WHERE mqtt_prefix = 'quarto'
RETURNING id, name, mqtt_prefix;
-- Simulação por padrão. Substituir por COMMIT só após conferir o retorno.
ROLLBACK;
```

Não execute esse comando para um dispositivo **já migrado**; a ausência de linhas retornadas é normal. Para reverter, confira primeiro firmware e ACL, e só então sincronize o prefixo no banco. O estado do hardware e do broker não é revertido automaticamente por SQL.

## 6. Limites de estrutura

- `+` captura um segmento; `horta-das-flores/+/telemetria` não captura quatro níveis e não captura dois níveis.
- Adicionar `distance` em `/telemetria` exige `topic_suffix=telemetria` e `telemetry_key` igual à chave do JSON no cadastro do sensor.
- O provisionador conhecido não permite dois sensores com mesmo `topic_suffix` dentro de uma chamada; para uma ESP32 que publica **múltiplos campos apenas em `/telemetria`**, é necessário revisar essa regra de unicidade antes do cadastro multissensor.
- O provisionamento de uma sala com mesmo nome por `owner_id` diferente pode criar salas duplicadas. Confira `rooms` e mantenha uma única sala lógica Horta das Flores.

Arquivos-fonte de backend da migração v7.5.3 devem ser guardados no repositório operacional/arquivo de patches, mas não copiados cegamente para versões futuras. Relacione este guia com [EMQX](EMQX_MQTT.md), [Onboarding](ONBOARDING_USUARIOS_DISPOSITIVOS_SENSORES.md) e [Supabase](SUPABASE.md).
