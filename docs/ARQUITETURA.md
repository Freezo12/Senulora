# Arquitetura — Sensora / Horta das Flores

## 1. Fluxo de dados

```text
     ESP32 Temp&Humi            ESP32 Ultrason
 temperature, humidity         distance (bruta)
          |                         |
          +-------- MQTT/TLS -------+
                        |
                 EMQX Cloud Serverless
                   |               |
                   |               +-- MQTT Subscribe --> Flutter (valor atual)
                   |
                   +-- Rule: horta-das-flores/+/telemetria
                        | HTTP POST Body ${.}
                        v
                  sensor-ingest (Edge Function, chave de ingestão)
                        |
              devices + sensors (catalogação)
                        |
              sensor_readings (histórico)
                        |
                  Supabase Auth/RLS
                        |
                   Flutter Sensora
                   |            |
             Gráficos 1h-30d   Reservatório: média/volume
```

O volume do reservatório é **derivado**, não medido diretamente pelo ultrassom. Na v7.6 ele é calculado na tela do app a partir de leituras individuais persistidas pelo Supabase (últimos 15 segundos) e da geometria cadastrada em `reservoir_configs`. Com o app fechado não há processamento de volume em segundo plano; a ingestão das distâncias brutas pode continuar.

## 2. Entidades do modelo

```text
auth.users ─ profiles
    |
    +─ mqtt_app_credentials (uma credencial do app por conta)
    +─ device_access (N:N; viewer/manager)
                          |
rooms ────── devices ──────+── sensors
                |          +── sensor_readings
                +── reservoir_configs (0 ou 1; apenas reservatórios)

platform_admins (papel global, independente de device_access)
mqtt_revocation_queue (ações manuais pendentes no EMQX)
```

`rooms` é agrupamento para visualização; a Horta das Flores é o ambiente único desejado. `devices.mqtt_prefix` é uma chave lógica para roteamento MQTT; seu valor pode conter uma barra, como `horta-das-flores/sensor-ultrason`. `sensors` registra o tipo, o campo (`telemetry_key`) e o sufixo de assinatura (`topic_suffix`). `sensor_readings` armazena leituras independentes das contas humanas.

## 3. Três tipos de identidade

1. **Conta humana:** e-mail/senha e sessão Supabase Auth.
2. **Credencial MQTT do aplicativo:** vinculada à conta por `mqtt_app_credentials.owner_id`; provisionada via `mqtt-admin-provision`; baixada pela Edge Function `mqtt-session`; senha nunca embutida no aplicativo.
3. **Credencial MQTT do hardware:** exclusiva por ESP32, cadastrada diretamente no EMQX; somente publica os tópicos próprios. A primeira ESP32 historicamente usa o username `Freezo`; isso não define o `mqtt_prefix`.

A autenticação humana **não** concede acesso MQTT automaticamente. O `device_access` controla dados Supabase, enquanto a ACL do EMQX controla assinaturas e publicações MQTT. Ambas precisam ser administradas.

## 4. Papéis e autorização

- `viewer`: vê os devices e históricos autorizados; não altera catálogo nem dimensões.
- `manager`: vê e pode configurar a geometria de reservatório via RLS; pode ser informado como manager em provisionamento administrativo de sensores existente. Não recebe automaticamente segredos administrativos.
- `platform_admin`: aparece na tabela `platform_admins`, pode usar a página global de Administração. **Não** é sinônimo de `manager`.
- `devices.owner_id` e `rooms.owner_id`: referências administrativas/legadas; podem ser `NULL`; não substituem `device_access`.

**Cuidado de implementação:** a função `device-admin-provision` conhecida concede `manager` ao `owner_id` do payload na criação. Isso é comportamento intencional que precisa ser compreendido antes de chamar a função.

## 5. Tópicos atuais

```text
horta-das-flores/sensor-temperatura/temperatura
horta-das-flores/sensor-temperatura/umidade
horta-das-flores/sensor-temperatura/telemetria
horta-das-flores/sensor-ultrason/telemetria
```

A ESP32 Ultrason **não precisa** publicar `/distancia`: o `topic_suffix` do sensor `distance` pode ser `telemetria`, e `telemetry_key` deve corresponder à chave real do JSON (`distance`, se confirmado).

O padrão da Rule `horta-das-flores/+/telemetria` captura **exatamente três níveis**. A versão v7.5.3 de `sensor-ingest` reconhece um prefixo de dois segmentos. O app deve receber payload JSON para o ultrassom; essa compatibilidade foi preparada no patch v7.6.

## 6. Histórico, retenção e ausência de dados

Os gráficos suportam `1h`, `6h`, `24h`, `7d`, `30d`; mostram lacunas onde não existem medições, sem inventar valores. Na configuração histórica do projeto há uma retenção operacional de **90 dias** para leituras brutas: confirme a existência/execução do cron antes de prometer preservação por prazo superior. Excluir uma conta não deve excluir `rooms`, `devices`, `sensors` nem `sensor_readings`.

A ESP32 desligada pode deixar a leitura atual indisponível, mas **não deve impedir consultas de dados previamente armazenados**. Erros `Connection reset by peer` indicam uma falha de comunicação com o Supabase, não que o sensor está desligado.

## 7. Cuidados de integração

- `device-admin-provision` da migração v7.5.3 aceita prefixos `horta-das-flores/sensor-*`, mas utiliza um UPSERT de sala com conflito `(owner_id,slug)`. Em contas criadoras diferentes, a mesma sala `horta-das-flores` pode voltar a ser duplicada. Inspecione `rooms` após provisionar e mantenha um único ambiente lógico — não interprete apenas o texto do nome como identidade da sala.
- Na implementação conhecida, um único corpo de `device-admin-provision` rejeita **dois sensores com o mesmo `topic_suffix`**. Isso importa quando vários sensores compartilham somente `/telemetria`; o catálogo/backend precisa de adaptação antes de cadastrá-los assim.
- Volume calculado usando medidas geométricas pode ser impreciso em caixas com degraus, tubulações, superfícies inclinadas ou zonas cegas do ultrassom. Mostrar sempre como estimativa.

Veja [ONBOARDING](ONBOARDING_USUARIOS_DISPOSITIVOS_SENSORES.md), [EMQX](EMQX_MQTT.md), [SUPABASE](SUPABASE.md) e [RESERVATORIO](RESERVATORIO_E_VOLUME.md).
