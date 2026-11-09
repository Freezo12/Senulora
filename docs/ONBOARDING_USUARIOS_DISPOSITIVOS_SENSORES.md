# Onboarding e ciclo de vida completo — Sensora / Horta das Flores

Este é o **manual operacional principal**. Abrange cadastro, credenciais, permissões, sensores, substituição de ESP32, suspensão e exclusão. O objetivo é manter o histórico íntegro e evitar permissões MQTT esquecidas.

> **Antes de qualquer operação destrutiva:** obtenha backup/exportação da base e do inventário MQTT; registre `device_id`, `mqtt_prefix` e username MQTT; nunca execute SQL de exclusão apenas com base no nome exibido. Contas e dispositivos reais não foram modificados por este documento.

## 0. Estado esperado do ambiente

```text
room.name = Horta das Flores
room.slug = horta-das-flores

ESP32 Temp&Humi
  mqtt_prefix = horta-das-flores/sensor-temperatura
  sensores = temperature / humidity
  telemetria = .../sensor-temperatura/telemetria
  tempo real = .../sensor-temperatura/temperatura e .../umidade

ESP32 Ultrason
  mqtt_prefix = horta-das-flores/sensor-ultrason
  sensor = distance
  único publish = .../sensor-ultrason/telemetria
```

O `mqtt_prefix` **não é** o username do EMQX. O nome amigável do device (`ESP32 Temp&Humi`) e o nome da room (`Horta das Flores`) podem mudar sem alterar tópicos MQTT. Prefixos mudam somente quando também forem sincronizados firmware, EMQX e Supabase.

### Edge Functions conhecidas

| Função | Verify JWT | Credencial/uso |
|---|---|---|
| `sensor-ingest` | OFF | `x-sensora-ingest-key` (somente EMQX → backend) |
| `device-admin-provision` | OFF | `x-sensora-provision-key` (uso administrativo) |
| `mqtt-admin-provision` | OFF | `x-sensora-provision-key` (uso administrativo) |
| `device-access-admin` | OFF | `x-sensora-provision-key` (uso administrativo) |
| `mqtt-session` | ON | JWT da conta humana |
| `delete-account` | ON | JWT da própria conta |
| `platform-access-admin` | ON | JWT + usuário em `platform_admins` |

**Segredos dessas funções nunca vão para o Flutter, repositório, prints ou documentos.** `Verify JWT OFF` não significa endpoint público irrestrito: a verificação do segredo no código é obrigatória.

## 1. Criar uma conta humana e uma credencial MQTT do app

1. Crie a conta pelo fluxo do Sensora ou Supabase Auth; obtenha o UUID em **Authentication → Users**. Na fase pré-v8, confirmação de e-mail e SMTP customizado ainda não estão concluídos.
2. No **EMQX Cloud → Authentication**, crie username/senha MQTT **exclusivos para essa conta** (não reutilize a credencial da ESP32).
3. No Supabase, teste `mqtt-admin-provision` usando POST e o header `x-sensora-provision-key` configurado no projeto:

```json
{
  "owner_id": "UUID_DA_CONTA_HUMANA",
  "host": "x111e181.ala.us-east-1.emqxsl.com",
  "port": 8883,
  "username": "USERNAME_MQTT_EXCLUSIVO_DO_APP",
  "password": "SENHA_MQTT_NOVA"
}
```

4. Confirme o resultado, com `mqtt_prefix: null` (correto para um app que pode receber acesso a vários dispositivos).
5. **Não conceda ACL ampla** de imediato. Uma conta sem `device_access` não deve visualizar devices no Supabase; MQTT também deve negar assinaturas antes do grant.

**Validação SQL (somente metadados):**

```sql
SELECT owner_id, username, host, port, mqtt_prefix
FROM public.mqtt_app_credentials
WHERE owner_id = 'UUID_DA_CONTA';
```

Jamais imprima/registre a senha descriptografada. O app autenticado utiliza `mqtt-session` para obtê-la pelo canal protegido.

## 2. Criar uma ESP32 física e seus sensores

1. Defina um identificador único no segundo segmento MQTT. Ex.: `sensor-temperatura`, `sensor-ultrason`, `sensor-temperatura-02`.
2. Programe ou confirme que a ESP32 publica exatamente os tópicos desejados. Combine o **payload JSON real** e a frequência de envio com quem controla o firmware.
3. Crie no EMQX uma **credencial de hardware exclusiva** por placa e libere apenas os `Publish` necessários.
4. Confira se a Rule `horta-das-flores/+/telemetria`, a HTTP Action `${.}` e o `sensor-ingest` atualizado estão implantados.
5. Use POST em `device-admin-provision`, com header administrativo `x-sensora-provision-key`.

### 2A. Exemplo: ESP32 Temp&Humi

```json
{
  "owner_id": "UUID_MANAGER_INICIAL",
  "room_name": "Horta das Flores",
  "room_slug": "horta-das-flores",
  "device_name": "ESP32 Temp&Humi",
  "mqtt_prefix": "horta-das-flores/sensor-temperatura",
  "sensors": [
    {"sensor_type":"temperature","display_name":"Temperatura","unit":"°C","topic_suffix":"temperatura","telemetry_key":"temperature","icon_key":"temperature","decimals":1,"sort_order":10},
    {"sensor_type":"humidity","display_name":"Umidade","unit":"%","topic_suffix":"umidade","telemetry_key":"humidity","icon_key":"humidity","decimals":1,"sort_order":20}
  ]
}
```

Tópicos esperados do hardware:

```text
horta-das-flores/sensor-temperatura/temperatura    (valor numérico ao vivo)
horta-das-flores/sensor-temperatura/umidade        (valor numérico ao vivo)
horta-das-flores/sensor-temperatura/telemetria    (JSON: {"temperature":25.2,"humidity":58.0})
```

### 2B. Exemplo: ESP32 Ultrason — somente telemetria

**Use o exemplo de `distance` apenas se o JSON real possuir essa chave.** O firmware pertence a outra pessoa; não presuma seu payload até confirmá-lo.

```json
{
  "owner_id": "UUID_MANAGER_INICIAL",
  "room_name": "Horta das Flores",
  "room_slug": "horta-das-flores",
  "device_name": "ESP32 Ultrason",
  "mqtt_prefix": "horta-das-flores/sensor-ultrason",
  "sensors": [
    {"sensor_type":"distance","display_name":"Distância","unit":"cm","topic_suffix":"telemetria","telemetry_key":"distance","icon_key":"sensor","decimals":1,"sort_order":10}
  ]
}
```

Tópico único: `horta-das-flores/sensor-ultrason/telemetria`. Payload hipotético: `{"distance":30.4}`. Para o app ver o valor **ao vivo**, a conta precisa de `ALLOW Subscribe` especificamente nesse tópico. Para o **histórico**, a Rule encaminha o JSON à Edge Function; `telemetry_key` precisa corresponder ao payload.

**Importante sobre `owner_id`:** nessa função ele indica o **manager inicial**. A implementação atual cria/upserta `device_access` com `role=manager` para esse UUID automaticamente. Não é um bug nem faz o Supabase provisionar automaticamente a ACL EMQX.

**Atenção ao ambiente único:** na função conhecida, `rooms` é upsertada com `(owner_id,slug)`. Uma ESP32 provisionada com outro `owner_id` pode criar uma **segunda** room chamada Horta das Flores. Após novo cadastro, execute a consulta do item 12 e consolide salas antes de dizer que existe somente uma. Futuro ajuste do provisionador deve reutilizar a room existente pelo `slug` global.

## 3. Dar acesso a outro usuário (sem duplicar ESP32)

A autorização é **por dispositivo**, abrangendo todos os sensores dele.

Via página **Admin** (somente `platform_admin`): escolha o device, busque usuário por e-mail/username MQTT, selecione `viewer` ou `manager`, conceda. A UI usa `platform-access-admin` (Verify JWT ON).

Via Edge Function administrativa `device-access-admin`:

```json
{
  "action": "grant",
  "user_id": "UUID_DA_CONTA_B",
  "mqtt_prefix": "horta-das-flores/sensor-ultrason",
  "role": "viewer"
}
```

Depois, no EMQX Authorization, adicione ao **username MQTT da conta B**:

```text
ALLOW Subscribe horta-das-flores/sensor-ultrason/telemetria
```

Para Temp&Humi use `.../temperatura` e `.../umidade`; acompanhe os `live_topics` retornados pela função. Teste B em uma sessão real. **Nunca recadastre a ESP32 somente para compartilhá-la.**

### Papel viewer, manager ou platform_admin?

- `viewer`: consulta o catálogo e histórico autorizados.
- `manager`: também configura `reservoir_configs` do dispositivo e pode ser a identidade administrativa usada na função de catálogo; não tem automaticamente acesso aos segredos administrativos.
- `platform_admin`: papel global registrado em `platform_admins`, necessário para usar a página Admin; não equivale a manager.

## 4. Alterar role, revogar acesso e suspender uma conta

### Alterar papel

Use `grant` novamente com `role: "manager"` ou `"viewer"` e o mesmo dispositivo; a ACL MQTT continua sendo de assinatura de tópico (sem distinção de role). Confirme `device_access` após alteração.

### Revogar acesso sem apagar device/histórico

```json
{
  "action": "revoke",
  "user_id": "UUID_DA_CONTA_B",
  "mqtt_prefix": "horta-das-flores/sensor-ultrason"
}
```

Em seguida **remova as ACLs `ALLOW Subscribe` no EMQX e desconecte a sessão MQTT em andamento**. Esse segundo passo não é automático. Confirme que B perdeu acesso ao histórico e ao valor ao vivo. Repita por cada device concedido.

### Suspensão sem excluir conta

Revogue todos os `device_access` da conta, corte sua autenticação/ACL MQTT e desconecte clientes. Se também for necessária uma suspensão de login, utilize os controles próprios do Supabase Auth adequados ao projeto, sem excluir dados operacionais. Registre a operação.

## 5. Adicionar, renomear, editar ou desativar sensores

- **Novo sensor na mesma ESP32:** execute `device-admin-provision` novamente com o **mesmo** `mqtt_prefix`, um `owner_id` que já seja `manager` e apenas a definição do sensor novo. Não crie outro device. Atualize payload firmware/ACL conforme novo tópico/chave. O catálogo do sensor é atualizado via upsert por `(device_id,sensor_type)`.
- **Renomear apresentação:** `UPDATE public.sensors SET display_name = 'Nome' WHERE ...` com `device_id + sensor_type` após SELECT. Não muda MQTT.
- **Mudar `telemetry_key`:** somente se o firmware mudou a chave JSON, validando que o campo novo existe; isso afeta as **próximas** leituras.
- **Mudar `topic_suffix`:** altera o tópico que o app tenta assinar. Atualize ACL e firmware em conjunto. Para Ultrason, `topic_suffix = telemetria` porque não há publicação `/distancia`.
- **Desativar sensor, preservando histórico:** `UPDATE public.sensors SET is_active = false WHERE device_id = 'UUID' AND sensor_type = 'distance'`. O sensor deixa de ser ingerido enquanto inativo; leituras antigas não são apagadas. Verifique se isso também o oculta da UI.
- **Reativar:** `SET is_active = true` após corrigir firmware/ACL/chave. Atenção a dados publicados no intervalo de inatividade: eles **não são recuperados automaticamente** se não foram persistidos.

**Limitação do provisionador v7.5.3:** ele recusa dois sensores no mesmo corpo JSON quando possuem o mesmo `topic_suffix`. Se você quiser que múltiplos campos (ex. temperatura e umidade) sejam assinados **somente** de `/telemetria`, não tente contornar criando dispositivos duplicados. É necessária evolução do catálogo/provisionador. A Ultrason tem só um sensor e não sofre essa restrição.

## 6. Renomear device ou alterar prefixo MQTT

### Apenas o nome visível (sem mudar tópicos)

```sql
UPDATE public.devices SET name = 'ESP32 Temp&Humi'
WHERE mqtt_prefix = 'horta-das-flores/sensor-temperatura'
RETURNING id, name, mqtt_prefix;
```

Não altera firmware, EMQX, permissões nem histórico.

### Alterar `mqtt_prefix` (mudança de identidade MQTT)

1. Registre o `device_id` e exporte as configurações/histórico.
2. Implante na ESP32 os **novos** tópicos.
3. Atualize ACL de Publish da ESP32 e Subscribe das contas, idealmente durante janela de manutenção.
4. Confirme que a Rule e a Edge Function reconhecem o novo padrão.
5. Atualize `devices.mqtt_prefix` (sempre por `device_id`/prefixo antigo, nunca altere dados de outras ESP32).
6. Atualize a tela MQTT/reconecte o app; teste ingestão e histórico.
7. Remova ACL antiga após confirmação. **Manter o mesmo `device_id` preserva histórico anterior** (sujeito à retenção).

## 7. Parar temporariamente ou retirar ESP32 de funcionamento

Uma ESP32 desligada fisicamente não apaga nada. Para desativação **administrativa** preservando seus registros:

```sql
-- Inspecione primeiro!
SELECT id, name, mqtt_prefix, is_active FROM public.devices
WHERE mqtt_prefix = 'horta-das-flores/sensor-ultrason';

-- Depois, se for o dispositivo correto:
UPDATE public.devices SET is_active = false
WHERE mqtt_prefix = 'horta-das-flores/sensor-ultrason'
RETURNING id, name, mqtt_prefix, is_active;
```

A versão examinada de `sensor-ingest` consulta apenas `devices.is_active=true`, então novas mensagens desse device **não serão persistidas** enquanto inativo. Revogue também o Publish da credencial física no EMQX ou desative a credencial e desconecte o cliente: a inativação no Supabase não impede fisicamente o broker de receber mensagens. Confirme se a UI mostra o dispositivo inativo ou o oculta.

Para voltar: habilite o device, restabeleça as ACL/credencial e reinicie o hardware. Teste uma mensagem nova e a leitura do banco.

## 8. Substituir uma ESP32 defeituosa — sem perder histórico

**Se a nova placa cumpre o mesmo papel de medição**, mantenha o registro lógico `devices.id` e o `mqtt_prefix` já existentes. Não execute `device-admin-provision` como novo dispositivo.

1. Registre o momento da troca, o sensor/modelo, a localização e as calibrações anteriores.
2. Crie uma **nova credencial física** no EMQX para a nova placa; configure TLS e os mesmos tópicos e chaves JSON do device lógico.
3. Desconecte e revogue a credencial da ESP32 antiga (evita publicações simultâneas no mesmo prefixo).
4. Mantenha `devices`, `device_access`, `sensors`, `sensor_readings` e `reservoir_configs` inalterados, a menos que o sensor físico tenha outra calibração.
5. Faça leitura de teste, confirme `sensor-ingest` e verifique o histórico anterior. Registre data de troca em controle operacional; o projeto atual não possui uma tabela obrigatória de manutenção.

**Se a função/métrica muda substancialmente**, cadastre um **novo dispositivo lógico** para não misturar séries incompatíveis; desative o antigo, preservando seu histórico.

## 9. Excluir conta humana (sem apagar ESP32)

O fluxo de autoexclusão usa `delete-account` **com Verify JWT ON**. Deve remover `auth.users`/perfil, `device_access` e `mqtt_app_credentials` pessoais; registrar revogação em `mqtt_revocation_queue`; **preservar** `rooms`, `devices`, `sensors`, `sensor_readings` e `reservoir_configs`.

Checklist:

1. Identifique a conta por UUID; registre todos os usernames MQTT e dispositivos com acesso.
2. Se for exclusão da própria conta pelo app, use o fluxo oficial que invoca `delete-account`. Não substitua arbitrariamente por `DELETE FROM auth.users` no SQL Editor.
3. Se for ação administrativa sobre **outra conta**, primeiro confira o procedimento do Supabase Auth usado no ambiente: excluir o usuário direto no painel pode **não executar** a mesma lógica administrativa da função `delete-account`. Garanta a limpeza dos vínculos/fila e as políticas aplicáveis.
4. Exclua/desative a credencial MQTT e ACL dessa conta no EMQX, atendendo `mqtt_revocation_queue`; desconecte sessões.
5. Confira que outras contas continuam vendo o mesmo device e o mesmo histórico, e que a própria conta não volta a entrar.

`devices.owner_id` pode virar `NULL`, sem perder autorização de um outro `manager` indicado por `device_access`.

## 10. Excluir definitivamente uma ESP32 (destrutivo)

**Só quando houver decisão explícita de descartar o device e suas leituras.** Para manutenção normal, prefira desativar (item 7) ou substituir (item 8). Não há botão confirmado de hard delete na UI v7.6; esta é uma operação administrativa de banco.

1. Bloqueie a credencial MQTT do hardware, remova Subscribe/Publish correspondentes e encerre conexões no EMQX.
2. Exporte/arquive as leituras e dados de `device`, `sensors`, `device_access`, `reservoir_configs` por `device_id`; registre o motivo e a aprovação.
3. Confirme que o prefixo **não** é `horta-das-flores/sensor-temperatura` se o alvo for a Ultrason.
4. Execute primeiro a consulta abaixo (somente leitura):

```sql
SELECT d.id, d.name, d.mqtt_prefix,
  (SELECT count(*) FROM public.sensors s WHERE s.device_id = d.id) AS sensores,
  (SELECT count(*) FROM public.sensor_readings sr WHERE sr.device_id = d.id) AS leituras,
  (SELECT count(*) FROM public.device_access da WHERE da.device_id = d.id) AS acessos
FROM public.devices d
WHERE d.mqtt_prefix = 'horta-das-flores/sensor-ultrason';
```

5. **Somente se o alvo estiver conferido e a perda do histórico for aceita**, use uma transação. Por padrão o exemplo termina em `ROLLBACK`: não exclui nada até que a equipe revise e troque explicitamente por `COMMIT`.

```sql
BEGIN;

-- Revise o prefixo antes de executar qualquer DELETE.
DELETE FROM public.sensor_readings
WHERE device_id IN (SELECT id FROM public.devices
  WHERE mqtt_prefix = 'horta-das-flores/sensor-ultrason');

DELETE FROM public.device_access
WHERE device_id IN (SELECT id FROM public.devices
  WHERE mqtt_prefix = 'horta-das-flores/sensor-ultrason');

DELETE FROM public.reservoir_configs
WHERE device_id IN (SELECT id FROM public.devices
  WHERE mqtt_prefix = 'horta-das-flores/sensor-ultrason');

DELETE FROM public.sensors
WHERE device_id IN (SELECT id FROM public.devices
  WHERE mqtt_prefix = 'horta-das-flores/sensor-ultrason');

DELETE FROM public.devices
WHERE mqtt_prefix = 'horta-das-flores/sensor-ultrason';

ROLLBACK; -- SIMULAÇÃO: após backup e revisão, substitua por COMMIT.
```

As FKs/triggers atuais do ambiente precisam ser verificadas. Uma restrição adicional pode impedir o DELETE, protegendo a integridade. Não tente desabilitar FKs nem desabilitar RLS para forçar exclusão. A exclusão não apaga automaticamente a credencial física do EMQX, nem a sala Horta das Flores (compartilhada com outros devices).

## 11. Retirar somente um sensor do dispositivo

**Desativação recomendada:** `sensors.is_active=false`, sem apagar `sensor_readings`. Atualize firmware/ACL para parar a publicação, se necessário. Não faça `DELETE FROM public.sensors` sem avaliar dependências e histórico: `sensor_type` pode identificar séries históricas.

Para um sensor trocado por outro do mesmo tipo, atualize metadados e documente calibração, sem apagar séries. Para um sensor com métrica diferente, crie um novo `sensor_type` e mantenha registros antigos inativos.

## 12. Manter somente a sala Horta das Flores

```sql
SELECT r.id AS room_id, r.name, r.slug, r.owner_id,
       d.id AS device_id, d.name AS device_name, d.mqtt_prefix
FROM public.rooms r
LEFT JOIN public.devices d ON d.room_id = r.id
ORDER BY r.slug, d.name;
```

Se houver salas antigas `quarto` e `reservatorio`, mova seus devices para a **única** sala com slug `horta-das-flores` e remova as antigas **apenas depois de verificar** que estão vazias. Se houver múltiplas salas com o mesmo `slug` por criadores distintos, selecione uma por `room_id`, investigue dependências e consolide de forma controlada; não use subconsulta que suponha unicidade sem primeiro conferir.

Exemplo seguro somente quando houver **exatamente uma** `horta-das-flores`:

```sql
BEGIN;
DO $$
DECLARE alvo uuid; n integer;
BEGIN
  SELECT count(*), min(id) INTO n, alvo
  FROM public.rooms WHERE slug = 'horta-das-flores';
  IF n <> 1 THEN
    RAISE EXCEPTION 'Esperada 1 sala Horta das Flores; encontradas %', n;
  END IF;
  UPDATE public.devices SET room_id = alvo
  WHERE room_id IN (
    SELECT id FROM public.rooms WHERE slug IN ('quarto','reservatorio')
  );
  DELETE FROM public.rooms r
  WHERE r.slug IN ('quarto','reservatorio')
    AND NOT EXISTS (SELECT 1 FROM public.devices d WHERE d.room_id = r.id);
END $$;
COMMIT;
```

## 13. Conferências finais para qualquer operação

```sql
-- Lista de devices e estado
SELECT id, name, mqtt_prefix, room_id, is_active
FROM public.devices ORDER BY mqtt_prefix;

-- Catálogo por ESP32
SELECT d.mqtt_prefix, s.sensor_type, s.display_name,
       s.topic_suffix, s.telemetry_key, s.is_active
FROM public.devices d JOIN public.sensors s ON s.device_id = d.id
ORDER BY d.mqtt_prefix, s.sort_order;

-- Permissões de banco
SELECT d.mqtt_prefix, da.user_id, da.role
FROM public.device_access da JOIN public.devices d ON d.id = da.device_id
ORDER BY d.mqtt_prefix, da.user_id;

-- Leituras recentes
SELECT d.mqtt_prefix, sr.sensor_type, sr.value, sr.measured_at
FROM public.sensor_readings sr JOIN public.devices d ON d.id = sr.device_id
ORDER BY sr.measured_at DESC LIMIT 40;
```

O SQL Editor opera com direitos administrativos; **não comprova RLS**. Valide acessos e revogações usando sessões reais no app, e no EMQX teste Publish/Subscribe sob o username correspondente.

## 14. Resumo de decisões

| Necessidade | Procedimento preferido |
|---|---|
| Nova conta | Supabase Auth + credencial EMQX de app + `mqtt-admin-provision` |
| Nova ESP32 | Credencial física EMQX + `device-admin-provision` + testes |
| Novo sensor na mesma ESP32 | `device-admin-provision` com mesmo prefixo e manager autorizado |
| Compartilhar com usuário B | `device-access-admin grant` ou Admin global + ACL Subscribe no EMQX |
| Trocar viewer por manager | Grant com role atualizado |
| Revogar de B | Revoke + remover ACL Subscribe e sessões no EMQX |
| Renomear ESP32 | Atualizar `devices.name` somente |
| Alterar tópico | Mudar firmware, ACL, `devices.mqtt_prefix`, `topic_suffix`, Rule se necessário |
| Parar temporariamente | `devices.is_active=false` + bloquear Publish físico se desejado |
| Substituir placa | Mesma identidade lógica/`device_id`, credencial física nova, placa antiga revogada |
| Excluir conta | Fluxo `delete-account` + revogação no EMQX; preservar histórico |
| Excluir ESP32 definitivamente | Backup + desligar EMQX + hard delete transacional e validado |
| Tirar um sensor | `sensors.is_active=false`, preservar leituras |
| Gerir reservatório | `reservoir_configs` via tela própria, manager; ver guia de volume |
