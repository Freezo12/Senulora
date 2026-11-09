# Sensores da Sensora — o que medem e o que informam à Horta das Flores

**Objetivo:** permitir que usuários, gestores e equipe de manutenção entendam a diferença entre **valor medido diretamente** e **informação calculada**, como litros de água. Este documento descreve os sensores atualmente cadastrados e suas limitações; não substitui calibração ou manual do fabricante.

## 1. Visão geral

| Dispositivo | Sensor | Medição direta | Unidade | Benefício para a horta |
|---|---|---|---|---|
| ESP32 Temp&Humi | DHT11 ou conjunto de temperatura/umidade instalado | Temperatura do ar | °C | Conhecer as condições térmicas do ambiente monitorado |
| ESP32 Temp&Humi | DHT11 ou conjunto de temperatura/umidade instalado | Umidade **relativa do ar** | % UR | Observar períodos de ar mais seco ou úmido |
| ESP32 Ultrason | Ultrassônico (modelo físico a confirmar) | Distância do sensor à superfície da água | cm | Identificar a distância até a água no reservatório |
| Sensora (software) | Cálculo derivado de geometria e distância | Altura de água, volume e percentual | cm, L, % | Estimar quanta água resta no reservatório |

**Não existe, apenas com DHT11 e ultrassom, uma medição direta de umidade do solo, qualidade da água, pH, vazão, pressão ou temperatura da água.** Não inferir tais medidas a partir do painel sem o sensor específico.

## 2. Temperatura do ar — ESP32 Temp&Humi

A medição informa o **ar na posição física do DHT11**, não a temperatura das raízes, do solo, da água ou de toda a horta uniformemente. A localização do sensor importa: sol direto, caixa fechada, proximidade do ESP32 e gotículas podem enviesar resultados.

- `sensor_type`: `temperature`.
- `telemetry_key`: `temperature` quando o JSON for, por exemplo, `{"temperature":25.1}`.
- `unit`: `°C`.
- Tópico ao vivo: `horta-das-flores/sensor-temperatura/temperatura` (valor numérico).
- Tópico histórico: `horta-das-flores/sensor-temperatura/telemetria` (JSON combinado).

**Informação ao usuário:** temperatura atual, mínimo/média/máximo do período e evolução histórica. Sem conhecer a cultura plantada, não exibir recomendações universais de temperatura ideal.

## 3. Umidade relativa do ar — ESP32 Temp&Humi

Umidade relativa (%) representa a quantidade de vapor d'água em relação à condição de saturação do **ar** àquela temperatura. **Não é umidade do solo** e não prova necessidade de irrigação. Varia com temperatura, ventilação e exposição do sensor.

- `sensor_type`: `humidity`.
- `telemetry_key`: `humidity`.
- `unit`: `%`.
- Tópico ao vivo: `horta-das-flores/sensor-temperatura/umidade`.
- Tópico histórico: `horta-das-flores/sensor-temperatura/telemetria`.

**Informação ao usuário:** ambiente mais seco ou úmido e tendência histórica. Quedas/elevações súbitas exigem conferir posição e integridade do sensor antes de tomar decisões de manejo.

## 4. Ultrassom — ESP32 Ultrason

O ultrassom detecta o eco refletido pela superfície e fornece uma **distância**, não litros nem percentual diretamente. O sensor deve estar apontado para baixo, com caminho livre, e a instalação precisa informar a distância vertical entre a face ativa e o fundo interno da caixa. O modelo exato do sensor, sua zona cega, proteção contra umidade e faixa útil ainda precisam ser confirmados com quem possui a placa.

- `sensor_type`: `distance`.
- `telemetry_key`: `distance` **se** o JSON publicado realmente usar essa chave; confirmar o payload recebido no EMQX.
- `unit`: `cm`.
- **Único Publish:** `horta-das-flores/sensor-ultrason/telemetria`.
- Exemplo ilustrativo de payload: `{"distance":30.4}`.

**Leitura direta na tela Distância:** mostra centímetros e histórico de leituras individuais. Se o gráfico estiver vazio, ainda não há leituras persistidas no intervalo escolhido (ou a ingestão precisa de diagnóstico).

**Riscos físicos:** espuma, ondas, inclinação do sensor, paredes próximas, condensação, reflexos múltiplos e área mínima de detecção alteram a leitura. Evite interpretar uma leitura isolada como mudança real de volume.

## 5. Nível e volume de água — calculados pelo Sensora

O usuário `manager` configura o **formato e as dimensões internas** do reservatório, além da distância **face do sensor → fundo da caixa**. O app calcula uma média de **pelo menos 10 leituras válidas nos últimos 15 segundos**. Leituras inválidas e valores extremos são descartados.

```text
altura da água (cm) = [distância face do sensor → fundo] - [distância média até a água]
volume (L) = volume geométrico correspondente à altura da água em cm³ ÷ 1000
preenchimento (%) = 100 × [volume estimado] / [capacidade geométrica estimada]
```

A altura da água é limitada ao intervalo físico 0..altura interna. O cálculo é **estimativa**, e não medição direta de massa ou volume; depende de geometria, montagem e qualidade do eco.

Formatos da v7.6: **retangular, cilíndrico vertical, cone vertical** (ponta para cima ou para baixo) e **tronco de cone vertical**. Caixas com degraus, tubulações internas ou formato irregular podem ter erro significativo: o ideal futuro é uma tabela de calibração volume × altura.

O app não promete volume calculado com menos de 10 amostras **nesse intervalo de 15 segundos**. Se a placa publicar uma distância a cada 30 ou 60 segundos, o painel deverá mostrar **Aguardando medições suficientes**, não um número fictício.

### Exemplo didático — caixa retangular

Dimensões internas: altura 100 cm, largura 60 cm, comprimento 80 cm. Face do sensor até o fundo: 100 cm. Distância média até a água: 30 cm.

- Altura calculada de água: **70 cm**.
- Capacidade total: **480 L**.
- Volume estimado: **336 L**.
- Preenchimento: **70%**.

Nesse formato a seção transversal é constante. Para cones, **70% da altura não significa 70% da capacidade**. Os números do exemplo não vêm de medições reais.

## 6. Qual informação oferecer na interface?

| Informação | Origem | Como apresentar |
|---|---|---|
| Temperatura atual | Leitura do sensor | `25,1 °C`, indicando indisponibilidade se não houver leitura |
| Umidade relativa atual | Leitura do sensor | `58% UR`, não confundir com umidade do solo |
| Distância atual | MQTT Ultrason | `30,4 cm`, com aviso de que é distância sensor-água |
| Distância média | Calculada sobre leituras recentes persistidas | `30,3 cm`, incluir quantidade de amostras |
| Volume estimado | Geometria cadastrada + distância média | `336 L` **estimados** |
| Capacidade | Dimensões cadastradas | `480 L` **estimados** |
| Preenchimento | Volume / capacidade | `70%` **estimados** |
| Histórico | `sensor_readings` | Períodos 1h/6h/24h/7d/30d com lacunas reais |

Não existem alertas agronômicos universais validados por esta implementação. Qualquer recomendação automática futura deve considerar espécie cultivada, instalação, calibração e evidência adequada.

## 7. Operação e cuidados

- **Sensor offline:** manter registro e histórico; distinguir falha MQTT, falta de HTTP ingest e ausência de leitura.
- **Calibração:** conferir medidas internas e distância real sensor-fundo com régua/fita; verificar água em alturas conhecidas.
- **Troca física:** registrar data e novo modelo; reutilizar a identidade lógica da ESP32 somente se a métrica e o padrão continuarem equivalentes.
- **Privacidade:** histórico de sensores não equivale a dados de conta humana; acesso é por `device_access` e ACL MQTT em sistemas separados.
- **Manutenção:** não usar volume estimado como único mecanismo de segurança para evitar transbordamento ou falta crítica de água.

Leia [Reservatório e Volume](RESERVATORIO_E_VOLUME.md), [Arquitetura](ARQUITETURA.md) e [Onboarding](ONBOARDING_USUARIOS_DISPOSITIVOS_SENSORES.md).
