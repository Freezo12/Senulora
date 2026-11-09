# Checklist de validação — Sensora Horta das Flores (pré-v8)

**Edição documental:** 04/11/2026. A versão do aplicativo relatada no computador original é `1.3.0+7`; não altere numeração apenas por causa desta documentação. A identidade Android e publicação pública fazem parte da etapa v8 ainda não iniciada.

## 1. Código Flutter e interface

- [ ] `flutter analyze` retorna `No issues found!`.
- [ ] `flutter test` passa (incluindo matemática do reservatório e lacunas do histórico).
- [ ] Android Studio executa `lib/main.dart` no emulador Android usando `--dart-define-from-file=env/prod.json`.
- [ ] Login, logout, recuperação e exclusão de conta são testados segundo sua disponibilidade atual.
- [ ] Exclusão da própria conta não provoca tela vermelha/assert `_dependents.isEmpty`.
- [ ] Gráficos 1h/6h/24h/7d/30d mostram lacunas reais, cobertura e estatísticas sem congelar.
- [ ] Acentos como *Períodos*, *médias*, *histórico* e *Distância* aparecem corretamente em UTF-8.
- [ ] Seletor da aba Admin não apresenta `RIGHT OVERFLOWED` com prefixos longos.
- [ ] Configuração do reservatório permite tocar e editar todos os campos com teclado aberto, rolar e salvar (patch v7.6.3).
- [ ] `Reservatório` mostra **Aguardando medições suficientes** se houver menos de 10 leituras válidas em 15 segundos.
- [ ] A ESP32 Ultrason pode usar `telemetria` como único tópico de Publish.
- [ ] Viewer vê a configuração do tanque, mas não pode editar; manager pode salvar dimensões.

## 2. Supabase e segurança

- [ ] O ambiente único `Horta das Flores` (`rooms.slug=horta-das-flores`) contém as duas ESP32 lógicas.
- [ ] `devices.mqtt_prefix` tem `horta-das-flores/sensor-temperatura` e `horta-das-flores/sensor-ultrason`.
- [ ] `sensor-ingest` v7.5.3 aceita prefixo com `/` e formato Body `${.}`.
- [ ] `device-admin-provision` v7.5.3 aceita o padrão novo sem apagar outros dispositivos.
- [ ] `reservoir_configs` v7.6 existe com RLS e manager-only para escrita.
- [ ] `device_access` concede acesso somente aos devices corretos; nenhuma permissão implícita por `owner_id`.
- [ ] `platform_admins` contém somente administradores autorizados.
- [ ] `mqtt_app_credentials` é criptografada no servidor, com `mqtt_prefix=NULL` onde a conta acessa múltiplos devices.
- [ ] Funções JWT ON: `mqtt-session`, `delete-account`, `platform-access-admin`.
- [ ] Funções JWT OFF **com segredo próprio**: `sensor-ingest`, `mqtt-admin-provision`, `device-admin-provision`, `device-access-admin`.
- [ ] Cron de retenção do histórico foi conferido quanto à execução e prazo real (90 dias no desenho atual).

## 3. EMQX / integração

- [ ] Broker TLS/8883 responde; credenciais do hardware são diferentes das do aplicativo.
- [ ] Rule `SELECT * FROM "horta-das-flores/+/telemetria"` está ativa após a migração concluída.
- [ ] Action HTTP usa POST, endpoint `sensor-ingest`, Body `${.}` e header `x-sensora-ingest-key` protegido.
- [ ] Temp&Humi publica corretamente temperatura, umidade e telemetria.
- [ ] Ultrason publica **somente** `horta-das-flores/sensor-ultrason/telemetria`.
- [ ] `telemetry_key` de Ultrason corresponde ao **JSON real** do firmware (confirmar com o responsável pela ESP32).
- [ ] EMQX autoriza `Publish` apenas para a ESP32 física no seu tópico, e `Subscribe` apenas para cada usuário MQTT do app com acesso.
- [ ] Usuários revogados perderam ACL e sessões MQTT ativas; sem `Subscribe #` amplo.
- [ ] Histórico ainda chega independentemente de o Flutter estar aberto.

## 4. Acessos e ciclo de vida

- [ ] Conta A com manager vê dados, histórico e configura o tanque; conta B com viewer vê sem alterar.
- [ ] Conta B antes do grant não vê o device; após grant + ACL, recebe valor ao vivo e histórico antigo.
- [ ] A tela Admin só aparece e funciona para `platform_admin`.
- [ ] Revogação retira histórico/visibilidade e ACL MQTT sem excluir device/sensores/leituras.
- [ ] Rotação ou troca de ESP32 preserva `device_id` e histórico quando a métrica é a mesma.
- [ ] Desativação não destrói leituras; exclusão definitiva só é executada depois de backup e aprovação.
- [ ] Excluir uma conta não exclui `rooms`, `devices`, `sensors`, `sensor_readings` nem dados operacionais de outros usuários.
- [ ] A fila `mqtt_revocation_queue` é reconciliada manualmente no EMQX.

## 5. Reservatório — testes quantitativos

- [ ] Retangular: 80 × 60 × 100 cm; sensor-fundo 100 cm; média 30 cm → **336 L / 480 L = 70%**.
- [ ] Cilindro vertical: conferir capacidade π×r²×h.
- [ ] Cone vertical: testar ponta para baixo e para cima (percentual não linear).
- [ ] Tronco de cone vertical: testar diâmetros inferior e superior distintos.
- [ ] Distância menor/maior que a faixa física é tratada sem volume impossível.
- [ ] 9 leituras válidas/15 s → nenhum volume; 10 válidas → média/volume se geometria correta.
- [ ] Mudança de formato e dimensões reconfigura o cálculo sem apagar `sensor_readings`.
- [ ] Umidade relativa do ar não é confundida com umidade do solo; temperatura do ar não é temperatura da água.

## 6. Dependências da v8 (pendentes)

- [ ] Definir identidade Android definitiva: nome de app **Sensora**, `applicationId` planejado `com.sensora.iot`, conferir assinatura e histórico de publicação antes de definir versionCode.
- [ ] Comprar/configurar domínio próprio e site de suporte.
- [ ] Configurar SMTP próprio, confirmar e-mail e testar deep links de login/recuperação; não ligar confirmação antes da validação.
- [ ] Política de privacidade, Data Safety, página pública de solicitação de exclusão de conta e termos quando aplicáveis.
- [ ] Ícone adaptativo, splash, assets da Google Play.
- [ ] Keystore/assinatura da versão de distribuição com backup seguro; build `.aab` e teste interno na Play Console.
- [ ] Revisar API Android/targetSdk vigente no momento da publicação e requisitos atuais da Google Play.
- [ ] Revisar tratamento amigável de rede e preservação de último gráfico durante falhas temporárias do Supabase.
- [ ] Documentar testes físicos de sensores, precisão, consumo e condições de implantação.

## 7. Evidências da validação

Registrar em cada ciclo de release: data, commit Git/hash do código, versão Flutter/Dart, modelo Android, AVD/aparelho, resultado `flutter analyze`, `flutter test`, URLs funcionais **sem segredos**, IDs lógicos dos dispositivos testados, resultado de consultas SQL agregadas, usuários de teste, quem aprovou e pendências. A revisão documental, isoladamente, não demonstra que a migração está aplicada no ambiente real.
