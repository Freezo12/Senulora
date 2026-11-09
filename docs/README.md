# Documentação oficial — Sensora | Horta das Flores

**Edição documental:** pré-v8, consolidando as funcionalidades até a v7.6 (04/11/2026).
**Versão do `pubspec.yaml` informada:** `1.0.0+1` — não alterada por este pacote.
**Aplicativo Flutter ativo:** `sensora_app/` • **Documentação:** `docs/` na raiz de `sensora_flutter_starter`.

> Este material descreve a configuração pretendida e o comportamento do código das versões examinadas. A implantação de Edge Functions, SQL e ACLs no ambiente real deve ser confirmada por testes. Documentos **não** executam migrações nem alteram os dados.

## Identidade do projeto

- **Instalação/ambiente principal:** Horta das Flores (`room.slug = horta-das-flores`).
- **Padrão MQTT:** `horta-das-flores/sensor-<identificador>/<tipo-de-dado>`.
- **ESP32 Temp&Humi:** `horta-das-flores/sensor-temperatura`; mede temperatura e umidade.
- **ESP32 Ultrason:** `horta-das-flores/sensor-ultrason`; publica **somente** `horta-das-flores/sensor-ultrason/telemetria` com a distância bruta do sensor.
- **EMQX Cloud Serverless:** broker TLS porta 8883; permissões MQTT independentes do Supabase.
- **Supabase:** autenticação, contas, catálogo, permissões, histórico, administração e configuração geométrica do reservatório.
- **Modelo de acesso:** `viewer`, `manager` por dispositivo e `platform_admin` global. Uma pessoa pode ter papéis diferentes em dispositivos distintos.

O `mqtt_prefix` é a identidade de roteamento MQTT do dispositivo: o assunto da telemetria é sempre `<mqtt_prefix>/telemetria`. **O nome da sala, o nome amigável da ESP32 e o username MQTT são conceitos diferentes.**

## Índice dos documentos

| Documento | Para que serve |
|---|---|
| [ARQUITETURA.md](ARQUITETURA.md) | Fluxos ESP32 → EMQX → Supabase → Flutter, entidades, autenticação, histórico e limites |
| [ONBOARDING_USUARIOS_DISPOSITIVOS_SENSORES.md](ONBOARDING_USUARIOS_DISPOSITIVOS_SENSORES.md) | Guia operacional completo: criar, compartilhar, editar, substituir, desativar e remover contas, ESP32 e sensores |
| [SUPABASE.md](SUPABASE.md) | Tabelas, RLS, Edge Functions, consultas, retenção e pontos de segurança |
| [EMQX_MQTT.md](EMQX_MQTT.md) | Tópicos oficiais, Rule HTTP, credenciais, ACLs e sincronização manual |
| [SENSORES_HORTA_DAS_FLORES.md](SENSORES_HORTA_DAS_FLORES.md) | O que temperatura, umidade e ultrassom medem; interpretação e utilidade para a horta |
| [RESERVATORIO_E_VOLUME.md](RESERVATORIO_E_VOLUME.md) | Configuração do formato, média de 10 leituras/15 s, geometria, litros e percentual |
| [ADMIN_ACESSOS_V7_5.md](ADMIN_ACESSOS_V7_5.md) | Admin global, viewer/manager, grant/revoke e segurança |
| [MIGRACAO_MQTT_HORTA_DAS_FLORES.md](MIGRACAO_MQTT_HORTA_DAS_FLORES.md) | Migração dos tópicos de dois para três níveis e validação sem perda do histórico |
| [OPERACOES_MANUTENCAO_E_DIAGNOSTICO.md](OPERACOES_MANUTENCAO_E_DIAGNOSTICO.md) | Rotina de manutenção, consultas, falhas de rede, ingestão e recuperação |
| [REVISAO_ESTRUTURA_FLUTTER.md](REVISAO_ESTRUTURA_FLUTTER.md) | Organização do código e convenções de patches |
| [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) | Checklist pré-v8, testes de aceitação e publicação Android |

## Regra de ouro

```text
Conta humana (Supabase Auth) ─ device_access ─ ESP32 ─ sensors ─ sensor_readings
         │                          │
         └─ credencial MQTT do app  └─ credencial MQTT física da ESP32
```

- **Revogar acesso**: retira uma pessoa sem apagar o dispositivo ou as leituras.
- **Excluir conta**: retira os dados pessoais e o acesso; preserva catálogo e histórico operacional (observada a política de retenção).
- **Desativar dispositivo**: marca `devices.is_active = false`, preservando dados, e corta a publicação/autenticação do hardware no EMQX conforme necessidade.
- **Excluir dispositivo definitivamente**: operação excepcional que pode destruir histórico e referências, com backup e confirmação.
- **Trocar ESP32 física**: sempre que o mesmo dispositivo lógico for mantido, é possível preservar o mesmo `device_id`/`mqtt_prefix` e o histórico.

## Segurança e escopo

Nunca publicar no repositório/arquivos de documentação: senhas Wi‑Fi/MQTT, JWTs, `SENSORA_PROVISION_KEY`, `SENSORA_INGEST_KEY`, chave service-role/secret ou `MQTT_CREDENTIALS_MASTER_KEY`. `env/prod.json` deve conter apenas configurações públicas de compilação.

As configurações da v8 (domínio, SMTP, confirmação de e-mail, identidade Android, assinatura e Google Play) ainda estão pendentes. A documentação é válida para a fase de testes descrita e **não substitui validação no Supabase/EMQX reais**.
