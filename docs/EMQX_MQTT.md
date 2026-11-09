# EMQX / MQTT — Horta das Flores

## 1. Convenção oficial

```text
horta-das-flores/sensor-<identificador>/<tipo-de-dado>
```

- Raiz fixa deste projeto: `horta-das-flores`.
- Segundo nível: **dispositivo único**, não necessariamente um sensor físico; use nomes exclusivos quando houver ESP32 semelhantes (ex.: `sensor-temperatura-02`).
- Terceiro nível: o dado publicado (`temperatura`, `umidade`, `telemetria` etc.).

| ESP32 | `mqtt_prefix` no Supabase | Tópicos atuais |
|---|---|---|
| Temp&Humi | `horta-das-flores/sensor-temperatura` | `/temperatura`, `/umidade`, `/telemetria` |
| Ultrason | `horta-das-flores/sensor-ultrason` | **somente** `/telemetria` |

Exemplos completos:

```text
horta-das-flores/sensor-temperatura/temperatura
horta-das-flores/sensor-temperatura/umidade
horta-das-flores/sensor-temperatura/telemetria
horta-das-flores/sensor-ultrason/telemetria
```

Se o tópico publicar `horta-das-flores/sensor-ultrason/telemetria`, `devices.mqtt_prefix` deve ser `horta-das-flores/sensor-ultrason` (sem a parte `/telemetria`). `sensors.telemetry_key` é a chave do **payload JSON**, não um trecho do tópico.

## 2. Credenciais e broker

- Broker atual: `x111e181.ala.us-east-1.emqxsl.com`.
- Porta MQTT/TLS: `8883`.
- Username MQTT da ESP32 física: criado em EMQX Authentication; preferencialmente único por ESP32. A ESP32 Temp&Humi historicamente usa `Freezo`.
- Username MQTT do aplicativo: criado por conta humana e guardado criptografado em `mqtt_app_credentials` por `mqtt-admin-provision`; seu `mqtt_prefix` pessoal deve normalmente ficar `NULL`.

**Credenciais não identificam automaticamente o dispositivo.** A identificação usada na ingestão é o **tópico recebido**, associado ao `mqtt_prefix` cadastrado no Supabase.

## 3. Rule Engine → Supabase

Para a instalação Horta das Flores, após a migração:

```sql
SELECT *
FROM "horta-das-flores/+/telemetria"
```

`+` corresponde a **um único segmento**. A Rule captura a telemetria de cada ESP32 identificada no segundo nível, mas não captura `horta-das-flores/telemetria` nem `horta-das-flores/estufa/a/telemetria`.

**HTTP Action** da Rule:

```text
Method: POST
URL: https://zagsfawrizzwxmxiehpf.supabase.co/functions/v1/sensor-ingest
Body: ${.}
Header: x-sensora-ingest-key = [segredo configurado no Supabase]
```

`Body: ${.}` encaminha metadados (incluindo `topic`, `payload`, timestamp e clientid) sem pressupor que toda ESP32 envia `temperature` ou `humidity`. A Edge Function deve estar na versão que sabe processar `payload` como JSON objeto ou string e extrair todo o prefixo anterior a `/telemetria` (v7.5.3). **Não use** corpo fixo com `"temperature": ${temperature}` e `"humidity": ${humidity}` para a Ultrason.

A Action HTTP não cria os tópicos e não substitui ACL. A origem das publicações continua sendo o firmware da ESP32.

## 4. ACL recomendada (mínimo privilégio)

| Identidade MQTT | Ação | Tópico permitido |
|---|---|---|
| Hardware Temp&Humi (`Freezo` se ainda ativo) | Publish | `horta-das-flores/sensor-temperatura/temperatura` |
| Hardware Temp&Humi | Publish | `horta-das-flores/sensor-temperatura/umidade` |
| Hardware Temp&Humi | Publish | `horta-das-flores/sensor-temperatura/telemetria` |
| Hardware Ultrason | Publish | `horta-das-flores/sensor-ultrason/telemetria` |
| App de uma conta autorizada em Temp&Humi | Subscribe | `/temperatura` e `/umidade` completos desse dispositivo |
| App de uma conta autorizada em Ultrason | Subscribe | `horta-das-flores/sensor-ultrason/telemetria` |

Exemplo: para a conta do app com acesso à Ultrason:

```text
ALLOW Subscribe horta-das-flores/sensor-ultrason/telemetria
```

Não confunda a assinatura para tempo real com o histórico. O histórico é controlado pela RLS do Supabase (`device_access`); MQTT requer ACL separada. Use política de **negação padrão** e regras específicas por username; teste a ordem efetiva/prioridade das regras no seu deployment. Não conceda `Subscribe #` ou `Publish #` a contas comuns.

## 5. Conceder e revogar acesso

- **Grant no Supabase** (`device_access`) → adicionar `ALLOW Subscribe` para o username MQTT da conta no EMQX.
- **Revoke no Supabase** → remover todos os `ALLOW Subscribe` do dispositivo daquela conta no EMQX e **desconectar sessões MQTT existentes**; só então considerar o acesso ao vivo revogado.
- Alterar role `viewer`/`manager` sem alterar quais devices a pessoa vê não obriga a alterar a ACL se a assinatura permanece idêntica.
- Se a conta é excluída, consumir/verificar a fila `mqtt_revocation_queue` e remover a credencial/ACL correspondente no EMQX. O Supabase não faz essa remoção automaticamente.

## 6. Parar, trocar ou remover uma ESP32

- **Parada temporária:** desabilitar/desconectar a ESP32 e, se a publicação não puder continuar, revogar seu Publish no EMQX; marcar `devices.is_active=false` no Supabase para a ingestão ignorá-la. Histórico preservado.
- **Troca física, mesmo dispositivo lógico:** criar/rotacionar credencial da nova placa, programar **exatamente os mesmos tópicos e formato de payload**, testar, bloquear a credencial da placa antiga; manter `devices.id` e `mqtt_prefix` para não perder continuidade do histórico. Se o sensor/calibração mudou, registrar a data e revalidar medidas.
- **Novo dispositivo lógico:** usar outro `mqtt_prefix` e outro `device_id` para não misturar históricos distintos.
- **Exclusão total:** bloquear publicação e acessos MQTT primeiro; só então excluir dados no Supabase com backup e aprovação. Ver procedimento em ONBOARDING.

## 7. Verificação operacional

No EMQX, confira mensagem/trace da Rule, tentativa de HTTP Action e resultado do POST. No Supabase consulte:

```sql
SELECT d.name, d.mqtt_prefix, r.sensor_type, r.value, r.measured_at
FROM public.sensor_readings r
JOIN public.devices d ON d.id = r.device_id
WHERE d.mqtt_prefix = 'horta-das-flores/sensor-ultrason'
ORDER BY r.measured_at DESC LIMIT 20;
```

Se a Rule recebe mensagens mas a tabela não recebe leituras, verificar `sensor-ingest` (deploy, secret, `topic`, `payload`, `telemetry_key`, `is_active`). Se não existe mensagem na Rule, conferir firmware/tópico/Authentication/ACL. **Não mude o nome do tópico apenas no EMQX sem atualizar o firmware e `devices.mqtt_prefix`.**
