# Administração global de acessos — Sensora (v7.5+)

## 1. Quem pode administrar?

- `viewer`: lê apenas as ESP32 para as quais recebeu permissão.
- `manager`: lê e configura dados próprios da ESP32 autorizada, inclusive geometria de reservatório; não recebe automaticamente poder global.
- `platform_admin`: conta presente em `public.platform_admins` que pode acessar a aba **Administração** para conceder/revogar `device_access` de usuários.

A autorização por dispositivo cobre **todos os sensores** de uma ESP32. Não há autorização separada por sensor na implementação atual.

## 2. Ativar um administrador global

O projeto usa a tabela `platform_admins` criada pelo SQL de implantação da v7.5. No Supabase Auth, obtenha o UUID **da conta apropriada**. Depois, em SQL Editor:

```sql
INSERT INTO public.platform_admins(user_id)
VALUES ('UUID_DA_CONTA_ADMIN')
ON CONFLICT (user_id) DO NOTHING;

SELECT user_id, created_at FROM public.platform_admins;
```

Nunca deixe essa inserção disponível no Flutter. Para revogar a administração global, remova a linha correspondente após revisão do UUID e faça a sessão da conta atualizar/relogar.

## 3. Função que atende a interface

**`platform-access-admin`: Verify JWT ON.** O app envia JWT de Auth e a função verifica o papel global no servidor. Ela usa segredos privilegiados apenas no backend, nunca na UI.

Ações do contrato conhecido:

```json
{"action":"status"}
{"action":"devices"}
{"action":"access","device_id":"UUID_DEVICE"}
{"action":"search","query":"parte@email"}
{"action":"grant","device_id":"UUID_DEVICE","user_id":"UUID_CONTA","role":"viewer"}
{"action":"revoke","device_id":"UUID_DEVICE","user_id":"UUID_CONTA"}
```

As buscas são limitadas e podem retornar somente contas com credencial MQTT provisionada. O painel lista um número limitado de devices; não é uma ferramenta genérica de inventário sem paginação. **Um username MQTT não identifica sozinho a permissão Supabase**: a associação é feita ao UUID da conta.

## 4. Conceder acesso pelo aplicativo

1. Entre como `platform_admin`.
2. Abra **Administração** e selecione `ESP32 Temp&Humi` ou `ESP32 Ultrason` na **Horta das Flores**.
3. Busque o usuário pelo e-mail ou username MQTT (a conta precisa estar criada e, para busca, adequadamente provisionada).
4. Escolha `viewer` ou `manager`; confirme a concessão.
5. Em **EMQX → Authorization**, conceda `ALLOW Subscribe` somente aos tópicos do device à credencial MQTT pessoal do usuário.
6. Entre com a conta beneficiada no app e teste histórico + MQTT.

Para Ultrason:

```text
ALLOW Subscribe horta-das-flores/sensor-ultrason/telemetria
```

Para Temp&Humi, os tópicos de leitura MQTT direta são:

```text
ALLOW Subscribe horta-das-flores/sensor-temperatura/temperatura
ALLOW Subscribe horta-das-flores/sensor-temperatura/umidade
```

Se o contrato do Flutter passar a assinar telemetria para múltiplos sensores, também precisará da ACL específica correspondente. O histórico via Supabase usa RLS e não depende de `Subscribe`.

## 5. Alterar papel, revogar acesso, excluir usuário

**Alterar viewer/manager:** repita `grant` com o papel novo. Verifique RLS e a tela da conta; a ACL MQTT geralmente não muda quando os tópicos continuam os mesmos.

**Revogar dispositivo:** em Administração use Revogar. Em seguida remova os `ALLOW Subscribe` desse dispositivo no EMQX para a credencial da conta, **desconecte o cliente MQTT** e teste. A revogação do Supabase sozinha não corta a sessão MQTT já conectada.

**Excluir conta:** use o fluxo Auth/`delete-account`, preserve catálogo e histórico, e reconcilie `mqtt_revocation_queue` com o EMQX. Não use `DELETE FROM public.devices` para remover o usuário.

**Remover platform_admin:** retire somente a permissão global e peça novo login/refresh; isso não altera os papéis `manager`/`viewer` existentes em `device_access`.

## 6. Validação segura

```sql
SELECT d.name, d.mqtt_prefix, da.user_id, da.role
FROM public.device_access da
JOIN public.devices d ON d.id = da.device_id
ORDER BY d.name, da.user_id;

SELECT user_id, created_at FROM public.platform_admins;
```

Teste com **sessões reais**: uma conta sem o papel global precisa receber 403 ao tentar usar `platform-access-admin`; sem JWT, a chamada exige autenticação; com papel global, a ação autorizada deve funcionar. Nunca retire `Verify JWT` para contornar um 401.

**Limitações e melhorias futuras:** ACLs EMQX são manuais; no backend não há auditoria detalhada/paginação infinita para todos os usuários; a integração automática com EMQX precisaria ser construída com credenciais administrativas mantidas somente no servidor.

Consulte [Onboarding](ONBOARDING_USUARIOS_DISPOSITIVOS_SENSORES.md), [EMQX](EMQX_MQTT.md) e [Supabase](SUPABASE.md).
