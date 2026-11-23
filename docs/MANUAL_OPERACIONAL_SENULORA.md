# Senulora — Manual operacional e onboarding

**Edição:** 2026-11-17 · **Arquitetura:** Flutter/Android + Supabase + EMQX Cloud Serverless + ESP32.
**Aplicabilidade:** pacote `SENULORA_ADMIN_SERVERLESS_FASE1`, depois de publicar a Edge Function e validar o aplicativo.

> Este é o documento de referência para cadastro de usuários, dispositivos e sensores. O EMQX **não é gerenciado automaticamente** no plano Serverless atual. Não trate uma confirmação de cadastro no Supabase como confirmação de configuração no broker.

## 1. Entendendo as identidades e permissões

- **`platform_admin`**: autorização global em `public.platform_admins`, conferida no servidor. Pode fazer convites, registrar/desativar dispositivos e administrar permissões. **Não é** um papel de `device_access`.
- **`manager`**: papel concedido *por dispositivo* em `public.device_access`. Permite configurar o reservatório (e outras operações permitidas nas políticas atuais). Não dá administração global do Supabase nem do EMQX.
- **`viewer`**: papel por dispositivo, para acompanhar sensores e histórico, sem alterar configurações de gerente.
- **`owner_id`**: referência histórica/administrativa do registro; **não substitui** `device_access`. Pode ficar `NULL` quando uma conta é excluída. O registro e as medições permanecem.
- **Usuário Supabase Auth**: conta da pessoa para login no Senulora.
- **Usuário MQTT do aplicativo**: credencial individual criada no EMQX; é cadastrada no Supabase criptografada para uso por `mqtt-session`.
- **Usuário MQTT do ESP32**: credencial própria do equipamento, **diferente** da credencial de uma pessoa. Precisa de `ALLOW Publish`, não de permissões administrativas.

## 2. Pré-requisitos (uma única vez)

1. Abra o repositório atualizado e aplique o pacote Flutter de Administração.
2. Confira o resultado de `flutter analyze` e `flutter test` no Windows.
3. Publique no Supabase a função `senulora-admin-operations`, com **Verify JWT = ON**.
4. Confirme que a função tem `SUPABASE_URL`, uma chave server-side (`SUPABASE_SECRET_KEY` ou `SUPABASE_SERVICE_ROLE_KEY`) e `MQTT_CREDENTIALS_MASTER_KEY` com os **mesmos 32 bytes base64** já usados por `mqtt-session`. **Não envie valores aqui nem para o GitHub.**
5. Se quiser **mais de um sensor lendo o mesmo tópico JSON**, execute a migração opcional `20261117_shared_mqtt_topics.sql`. Ela remove somente a unicidade de `(device_id, topic_suffix)`; preserva a unicidade de `(device_id, sensor_type)` e `(device_id, telemetry_key)`.
6. Garanta que a conta operadora pertence a `public.platform_admins`. Não conceda esse acesso a usuários comuns.
7. Tenha acesso administrativo ao painel do **EMQX Serverless** para criação/revogação de usuários e ACLs manualmente.
8. Confira os redirecionamentos de convite/autenticação. Nesta versão o aplicativo ainda utiliza `sensora://login-callback` e `sensora://reset-password`.

**Ordem de publicação:** aplicar migração SQL, publicar função, executar validação controlada, instalar app atualizado. Evite liberar botões administrativos antes da função estar publicada.

## 3. Cadastro de novo usuário — passo a passo

**No aplicativo, conta `platform_admin`:**

1. Abra **Administração → Cadastros e operações → Usuários**.
2. Informe o e-mail e toque em **Convidar usuário**.
3. Verifique se o Supabase enviou o convite. A função chama `auth.admin.inviteUserByEmail`; o SMTP/limites de envio do Supabase devem estar configurados para produção. **Não** peça a senha pessoal do novo usuário ao administrador.
4. Oriente a pessoa a aceitar o convite e definir a própria senha, verificando o deep link.
5. Na seção **Usuários**, pesquise pelo e-mail e selecione a conta.

**No painel EMQX Serverless (obrigatório, manual):**

6. Crie um **usuário MQTT do aplicativo** para essa pessoa; defina uma senha forte.
7. Configure ACL **ALLOW Subscribe** *somente* para os tópicos dos dispositivos que ela poderá ver. Evite `#` e `+` genéricos. Garanta política de negação para os demais tópicos.

**De volta ao Senulora:**

8. Abra **Vincular credencial MQTT**, confirme a conta selecionada e informe **host TLS, porta, usuário e senha MQTT** cadastrados no broker. Clique em **Vincular credencial**. A senha é criptografada em AES-GCM no servidor e não entra em listagens.
9. Selecione um dispositivo no painel de **Acessos** existente, pesquise a pessoa e conceda `viewer` ou `manager`.
10. Ajuste no EMQX a ACL `ALLOW Subscribe` dos tópicos informados pelo aplicativo. **Uma concessão no Supabase não muda ACLs automaticamente.**
11. Teste o login do novo usuário, a leitura dos sensores permitidos e a negação dos sensores não atribuídos.

**Atenção:** os campos de MQTT no Senulora são credenciais de um **usuário MQTT**, não a senha administrativa do Dashboard EMQX.

## 4. Cadastro de novo ESP32 — passo a passo

**No firmware / equipamento:**

1. Defina Wi-Fi, endpoint do broker, porta TLS, usuário e senha MQTT exclusivos do **ESP32**. Configure certificado/TLS compatível e valide o payload. Não coloque segredo do Supabase `service_role` no firmware.
2. Escolha um prefixo único, por exemplo `horta-das-flores/sensor-estufa-02`.
3. Defina os tópicos reais que o firmware publica. Exemplo: `horta-das-flores/sensor-estufa-02/telemetria` com JSON `{"temperature":25.2,"humidity":60.3}`.

**No Senulora (conta platform_admin):**

4. Pesquise e selecione quem terá o papel `manager` inicial do novo dispositivo.
5. Abra **Registrar ESP32 e sensores**. Informe ambiente, slug, nome do ESP32 e prefixo MQTT.
6. Informe o primeiro sensor: tipo `temperature`, nome `Temperatura`, unidade `°C`, sufixo `telemetria` e chave JSON `temperature`.
7. Clique em **Registrar ESP32 (inativo)**. O sistema cria ambiente, dispositivo, sensor e acesso inicial `manager` no Supabase; por segurança, o dispositivo fica **inativo** até conferência do EMQX.
8. Para outro sensor no mesmo dispositivo, selecione o ESP32 no campo Dispositivo do painel Admin e informe `humidity`, `Umidade`, `%`, `telemetria`, `humidity`. Use **Adicionar sensor ao dispositivo selecionado**. Isto requer a migração de tópicos compartilhados do item 2.

**No EMQX Serverless (manual):**

9. Crie o **usuário MQTT do ESP32** e configure `ALLOW Publish` apenas nos tópicos publicados pelo firmware. Não dê `ALLOW Subscribe` amplo ao equipamento.
10. Para os usuários humanos com acesso, configure a ACL `ALLOW Subscribe` para os tópicos informados. Se o app usa um tópico `/telemetria`, conceda permissão sobre ele (e sobre outros tópicos realmente utilizados).
11. Teste mensagens reais no broker; confira nomes de tópicos e chaves JSON exatamente iguais aos cadastrados.

**De volta ao Senulora:**

12. Selecione o dispositivo e toque em **Ativar dispositivo**, confirmando que a conta/ACL no EMQX foi configurada.
13. Faça novo login ou reconecte o MQTT para recarregar o cadastro ativo. Confira Dashboard, gráficos, permissões e histórico.

**Nota técnica:** o cadastro no Supabase não transfere firmware nem configura automaticamente Wi-Fi/credenciais no ESP32. A coleta de histórico persistido também depende do serviço de ingestão existente, que deve ser validado separadamente.

## 5. Conceder, alterar e revogar acessos

1. No painel **Admin → Dispositivo**, selecione um dispositivo existente.
2. Pesquise o usuário MQTT/Supabase. Escolha `viewer` ou `manager` e toque em **Permitir**.
3. Copie os tópicos mostrados em **Etapa obrigatória no EMQX** e conceda manualmente `ALLOW Subscribe` ao usuário MQTT correto.
4. Para mudar de `viewer` para `manager`, aplique a nova concessão; isso altera `device_access.role`.
5. Para revogar, clique em **Revogar acesso**, confirme e **remova a ACL no EMQX**. Encerre a sessão MQTT atual da pessoa se necessário, para aplicar a revogação imediatamente.
6. Valide que a conta revogada não consegue mais ler dados daquele dispositivo por Supabase **nem** pelo broker.

**NÃO** confunda `platform_admin` com `manager`; admin global continua sendo configurado somente no backend.

## 6. Desativação de dispositivo ou sensor

- Para retirar um dispositivo de operação, selecione-o no Admin e toque em **Desativar dispositivo**. Isso define `devices.is_active=false`; as medições e vínculos existentes continuam persistidos. No EMQX, desative manualmente a publicação/ACL do ESP32.
- Para desativar um sensor, altere seu controle na lista de sensores. O registro e o histórico são preservados.
- Reative somente depois de verificar as ACLs e a publicação no EMQX. O dispositivo deve possuir pelo menos um sensor ativo.
- **Não faça DELETE físico do registro** para obter esse resultado: `sensor_readings.device_id` e `sensors.device_id` utilizam `ON DELETE RESTRICT` e o projeto preserva o histórico.

## 7. Exclusão administrativa de usuário

1. Identifique a conta exata pelo e-mail, ID e usuário MQTT.
2. No **EMQX Serverless**, remova a autenticação MQTT e as ACLs da pessoa e desconecte a sessão ativa. O Senulora não faz esta parte automaticamente.
3. No Senulora, pesquise a conta, selecione-a e toque em **Excluir conta**.
4. Marque que o EMQX já foi revogado e digite `EXCLUIR_CONTA`.
5. A função impede excluir a própria conta administrativa e contas em `platform_admins`.
6. O Auth user é removido. Conforme as FKs verificadas em 17/11/2026, `profiles`, `device_access` e `mqtt_app_credentials` são removidos por cascata; `devices.owner_id`, `rooms.owner_id` e `sensors.owner_id` tornam-se `NULL`; `sensor_readings` não é apagado.
7. Valide que outras contas com `device_access` continuam vendo o histórico. Dispositivos sem manager precisam ser atribuídos novamente por uma conta `platform_admin`.

> A confirmação do EMQX é uma declaração do operador, **não** uma verificação remota automática. Nunca exclua a conta se ainda houver credenciais MQTT com acesso no broker.

## 8. Operação segura e auditoria

- Não publique `env/prod.json`, `SENSORA_PROVISION_KEY`, chaves do Supabase, senhas MQTT, certificado privado ou assinatura Android no GitHub.
- `platform-access-admin` continua responsável pelo fluxo de grant/revoke existente. `senulora-admin-operations` é responsável por convites, credenciais de aplicativo, cadastros e ativação/desativação.
- Os novos endpoints são protegidos por JWT válido e confirmação de `platform_admins` no servidor; o cliente não pode definir sua própria permissão.
- As operações administrativas registram **logs mínimos** da ação com ID do operador/objeto; não existe uma tabela de auditoria permanente neste pacote. Considere retenção de logs da plataforma e auditoria persistente como melhoria futura.
- O mecanismo de provisionamento legado por `SENSORA_PROVISION_KEY` pode ser descontinuado **após homologação**, mas não apague as funções antigas antes de conferir dependências.
- A busca de usuários varre até 600 contas por solicitação e retorna no máximo 50 resultados. Para bases maiores, adicione uma estratégia paginada no backend.
- A criação de ambiente/dispositivo/sensores envolve múltiplas operações Supabase e não é transacional: em falha parcial, o dispositivo fica **inativo** e retorna seu UUID para diagnóstico. Não tente recadastrar com outro prefixo sem revisar a ocorrência.

## 9. Checklist de homologação funcional (executar antes de distribuir APK)

- [ ] `flutter analyze` e `flutter test` passam.
- [ ] A área Admin é visível apenas para `platform_admin`.
- [ ] Um usuário `viewer` não consegue chamar as funções privilegiadas com um JWT próprio (`403`).
- [ ] Convidar um e-mail de teste; convite chega e o usuário confirma sua conta.
- [ ] Buscar usuário recém-criado mesmo antes de registrar usuário MQTT.
- [ ] Vincular credencial MQTT de teste, sem enviar senha para logs.
- [ ] Criar ESP32 inicialmente inativo e adicionar mais sensores.
- [ ] Ativar após ACL do EMQX e validar Dashboard com leituras reais.
- [ ] Conceder `viewer` e `manager`, conferir diferença de permissões.
- [ ] Revogar acesso no Supabase **e** no EMQX e confirmar que o acesso MQTT realmente cessou.
- [ ] Desativar dispositivo, verificar que some da Dashboard e que o histórico continua armazenado.
- [ ] Excluir conta de teste com revogação manual prévia, conferir dados de dispositivos e histórico preservados.
- [ ] Testar falha do Supabase e rede MQTT indisponível sem mostrar falso sucesso.
- [ ] Testar cadastro incompleto/duplicado sem perda dos registros anteriores.
- [ ] Reabrir app no Android Studio, testar login, gráficos, reservatório e logout.

## 10. Resolução de problemas

| Sintoma | Diagnóstico inicial |
|---|---|
| `404` ao usar nova área Admin | Edge Function `senulora-admin-operations` ainda não publicada ou nome incorreto |
| `403 platform_admin_required` | Conta não está em `platform_admins`; não tente corrigir apenas escondendo botões |
| `mqtt_encryption_configuration_invalid` | `MQTT_CREDENTIALS_MASTER_KEY` ausente/inválida (32 bytes base64) |
| `invite_failed_check_email_or_smtp` | Confirme SMTP, limite de e-mails, conta existente e redirect permitido |
| `user_mqtt_not_provisioned` ao conceder acesso antigo | Vincule a credencial do usuário, criada previamente no EMQX |
| `sensor_create_failed...` com mesmo `/telemetria` | Aplique a migração opcional que remove a UNIQUE de `(device_id,topic_suffix)` |
| Dispositivo cadastrado, mas não aparece na Dashboard | Ainda `is_active=false`, sessão MQTT não recarregada, ou RLS/grant pendentes |
| Sem leituras em tempo real | Confirmar firmware, host/TLS, payload JSON, `telemetry_key`, `topic_suffix` e ACL do EMQX |
| Histórico não aparece | Verificar pipeline de ingestão e permissões de consulta no Supabase |
| Exclusão de conta falha | Conferir FKs/triggers, conta admin e logs da Edge Function; não limpar dados manualmente |

## 11. Como rodar o projeto do Git em outra máquina

Instalar Git, Flutter, Android Studio, Android SDK/AVD, plugins Dart/Flutter. Na máquina nova:

```powershell
git clone https://github.com/Freezo12/sensora-iot.git
cd sensora-iot\sensora_app
flutter doctor -v
flutter pub get
flutter analyze
flutter test
```

Abrir **somente a pasta `sensora_app`** no Android Studio; copiar de modo seguro `env/prod.json` para `sensora_app/env/prod.json`; configurar Run com `--dart-define-from-file=env/prod.json`; selecionar emulador ou Android físico. O código Dart interno mantém o nome do pacote `sensora` por compatibilidade; a identidade Android exibida é Senulora.

## 12. Mapa da documentação anterior e plano de consolidação

**Limitação:** os arquivos Markdown antigos da pasta `docs/` não estavam anexados a esta revisão e o repositório GitHub não pôde ser lido integralmente; a classificação abaixo foi feita **pelos nomes conhecidos**, não por comparação linha a linha. Nenhuma exclusão deve ocorrer automaticamente.

| Documento anterior (pasta `docs/`) | Destino recomendado após comparação do conteúdo |
|---|---|
| `ONBOARDING_USUARIOS_DISPOSITIVOS_SENSORES.md` | Incorporar neste manual; arquivar versão anterior após homologação |
| `SENSORES_HORTA_DAS_FLORES.md` | Preservar exemplos específicos de firmware e telemetria em anexo técnico |
| `EMQX_MQTT.md` | Incorporar operação de credenciais/ACLs, mantendo detalhes técnicos úteis |
| `MIGRACAO_MQTT_HORTA_DAS_FLORES.md` | Arquivar como histórico de migração (não apagar sem conferência) |
| `ADMIN_ACESSOS_V7_5.md` | Incorporar e substituir pelo fluxo de Admin atual, mantendo registro histórico |
| `SUPABASE.md` | Manter detalhes avançados de RLS, FKs, SQL, secrets e deploy em documento técnico separado |
| `RESERVATORIO_E_VOLUME.md` | Manter fórmulas e calibração, não diluir no onboarding |
| `ARQUITETURA.md` | Manter arquitetura técnica de referência |
| `OPERACOES_MANUTENCAO_E_DIAGNOSTICO.md` | Incorporar checklist operacional e manter procedimentos técnicos específicos |
| `RELEASE_CHECKLIST.md` | Manter checklist de publicação separado |
| `REVISAO_ESTRUTURA_FLUTTER.md` | Arquivar como relatório histórico de refatoração |
| `docs/README.md` | Substituir índice para apontar a este manual e aos anexos preservados |

**Organização final sugerida, após revisão de conteúdo:** `README.md` (índice do repositório), `docs/MANUAL_OPERACIONAL_SENULORA.md` (este documento), `docs/ARQUITETURA.md`, `docs/SUPABASE.md`, `docs/RESERVATORIO_E_VOLUME.md`, `docs/RELEASE_CHECKLIST.md` e `docs/historico/` (migrações e revisões antigas). Realocar apenas por commits Git reversíveis.

Para autorizar uma auditoria verdadeira dos docs antigos, envie um ZIP da pasta `docs/` gerado com `Compress-Archive -Path .\docs -DestinationPath .\docs_para_revisao.zip -Force`. Não inclua segredos.

## 13. Fontes dos contratos desta edição

Esta edição foi elaborada a partir de: código Flutter das Fases 4–8 enviado anteriormente; código colado de `platform-access-admin`, `mqtt-session`, `delete-account`, `mqtt-admin-provision`, `device-access-admin` e `device-admin-provision`; cinco CSVs SQL de 17/11/2026 com colunas, FKs, triggers, rotinas e políticas RLS. Exigências extras da nova implementação são indicadas no README do pacote.
