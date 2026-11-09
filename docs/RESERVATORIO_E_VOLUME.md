# Reservatório — configuração geométrica, distância, litros e porcentagem

**Estado v7.6 / interface com ajuste v7.6.3:** a ESP32 Ultrason publica leituras individuais no único tópico MQTT de telemetria; o **Sensora**, não o firmware, calcula uma distância média e estimativas geométricas. O cálculo é apresentado na tela do aplicativo, não há histórico de volume persistido nesta versão.

## 1. Dados de entrada

```text
ESP32 Ultrason → EMQX → sensor-ingest → sensor_readings (distance, cm)
       tópico: horta-das-flores/sensor-ultrason/telemetria
       exemplo ilustrativo: {"distance": 30.4}

Gestor (manager) → Sensora → reservoir_configs (geometria interna)
```

O JSON real ainda precisa ser confirmado com a pessoa que mantém a ESP32. `telemetry_key=distance` só funciona se essa chave existir no payload recebido. A unidade deve ser centímetros. O app assina a mesma telemetria para o valor MQTT ao vivo; o cálculo de média usa **leituras persistidas**.

## 2. Por que não usar uma única leitura?

Ondas, espuma e reflexos podem causar variações momentâneas no ultrassom. A v7.6 consulta a tabela `sensor_readings` aproximadamente a cada **3 segundos** e utiliza a janela móvel dos **últimos 15 segundos**:

1. Seleciona apenas leituras de `sensor_type=distance` do dispositivo escolhido, dentro do intervalo.
2. Elimina valores não finitos, zero/negativos e, quando há geometria válida, distâncias fora da faixa física com tolerância.
3. Exige **pelo menos 10 amostras válidas** antes do tratamento robusto.
4. Calcula a mediana e o desvio absoluto mediano (MAD), descartando valores muito discrepantes com tolerância mínima de 2 cm.
5. Exige **novamente pelo menos 10 amostras aceitas**; só então calcula a média aritmética e a estimativa de volume.

Assim, para ter resultado, a ESP32 precisa publicar **10 ou mais mensagens válidas em 15 s**; algo em torno de uma amostra/segundo é suficiente com margem. Não é obrigatório modificar o firmware para calcular a média; a placa pode continuar enviando a distância individual — desde que publique com frequência adequada e a Rule grave as leituras. Com menos amostras, aparece **Aguardando medições suficientes**.

O app não grava uma série permanente de volumes calculados; o histórico gráfico da tela Distância continua representando medições do sensor. Em caso de perda de conexão, não assumir que a última estimativa é atual.

## 3. Medidas a cadastrar (todas internas, cm)

- `height_cm` = altura interna útil do reservatório.
- `sensor_to_bottom_cm` = distância vertical entre **a face do transdutor** e o fundo interno (não necessariamente igual à altura total do tanque).
- Largura/comprimento ou diâmetros conforme a forma.

Se a face do sensor fica 3 cm acima da borda e a altura interna é 100 cm, `sensor_to_bottom_cm` poderá ser 103 cm. Configure a partir da montagem real, não chute a medida.

### Quatro formatos suportados

| Forma | Campos exigidos | Observações |
|---|---|---|
| Retangular | Altura, sensor-fundo, largura, comprimento | Seção transversal constante |
| Cilíndrico vertical | Altura, sensor-fundo, diâmetro | Eixo vertical; cilindro horizontal não é este modelo |
| Cone vertical | Altura, sensor-fundo, diâmetro, ponta para cima/baixo | O sentido do cone altera relação altura-volume |
| Tronco de cone vertical | Altura, sensor-fundo, diâmetro da base e do topo | Admite laterais inclinadas sem ponta; não modela degraus |

A geometria fica em `public.reservoir_configs`, vinculada ao `device_id`. Gestores (`manager`) podem editar; visualizadores (`viewer`) consultam.

## 4. Fórmulas de estimativa

**Altura da coluna d'água:**

```text
h = limitar(sensor_to_bottom_cm - distância_média_cm, mínimo=0, máximo=height_cm)
```

A capacidade total é o volume geométrico da forma preenchida até `H=height_cm`. Para obter litros, divida `cm³` por 1000.

**Retangular:** `V_cm3 = largura_cm × comprimento_cm × h`.

**Cilindro vertical:** `V_cm3 = π × (diâmetro_cm / 2)² × h`.

**Cone vertical:** raio da seção varia linearmente com a altura. Para ponta para **baixo**, `r(h) = (R × h / H)` e `V_cm3 = π × h × r(h)² / 3`; para ponta para cima, o volume até `h` corresponde a um tronco de cone com raio inferior `R` e raio na linha d'água `R × (1 − h/H)`.

**Tronco de cone vertical:** com raio inferior `r0` e superior `r1`, raio da linha d'água `rh = r0 + (r1−r0) × h/H` e `V_cm3 = π × h × (r0² + r0×rh + rh²) / 3`.

**Preenchimento:** `100 × V_atual / V_total`, limitado entre 0 e 100%. Para formatos de seção variável, **não substitua** pelo percentual da altura.

### Exemplo ilustrativo

Caixa retangular 80 × 60 × 100 cm, sensor-fundo = 100 cm e distância média = 30 cm:

- `h = 100 − 30 = 70 cm`.
- `capacidade = 80 × 60 × 100 ÷ 1000 = 480 L`.
- `volume = 80 × 60 × 70 ÷ 1000 = 336 L`.
- `% = 336 / 480 × 100 = 70%`.

Os valores acima são **simulados** e não se referem a medições reais da Horta das Flores.

## 5. Como configurar na interface

1. Abra Sensora e acesse **ESP32 Ultrason → Distância**.
2. Toque no ícone de ondas/água no canto superior direito.
3. Em **Reservatório**, toque em **Configurar reservatório** (se não abrir automaticamente).
4. Selecione o formato, preencha altura interna e sensor-fundo, mais largura/comprimento/diâmetro conforme o formato.
5. Toque em **Salvar configuração**. A conta precisa ser `manager` dessa ESP32.
6. Quando houver 10 ou mais leituras aceitas em 15 s, confira a indicação de **Água no Reservatório** com litros, percentual, capacidade, altura de água, distância média e número de amostras.

**Teclado no Android:** se os campos inferiores ficarem cobertos, instale o patch de interface **v7.6.3** (formulário rolável, foco visível e botão acessível). Não precisa alterar o banco para corrigir o teclado.

## 6. Como inspecionar o banco

```sql
-- Geometria armazenada
SELECT d.name, d.mqtt_prefix, c.*
FROM public.devices d
LEFT JOIN public.reservoir_configs c ON c.device_id = d.id
WHERE d.mqtt_prefix = 'horta-das-flores/sensor-ultrason';

-- Últimas amostras de distância
SELECT sr.measured_at, sr.sensor_type, sr.value
FROM public.sensor_readings sr JOIN public.devices d ON d.id = sr.device_id
WHERE d.mqtt_prefix = 'horta-das-flores/sensor-ultrason'
  AND sr.sensor_type = 'distance'
ORDER BY sr.measured_at DESC LIMIT 50;
```

`shape=NULL` apenas significa que ainda não existe configuração salva para aquele dispositivo. É normal a ESP32 Temp&Humi não possuir `reservoir_configs`.

## 7. Precisão, limites e segurança

- O volume é uma **estimativa geométrica**, não leitura direta do ultrassom; reservatórios com degraus, saliências e zonas mortas podem apresentar diferenças grandes.
- Evite dados incorretos: medir dimensões internas, verificar altura do sensor até o fundo, confirmar orientação e validar alguns níveis conhecidos manualmente.
- O modelo/alcance mínimo/máximo do sensor ultrassônico físico ainda precisa ser confirmado com o responsável.
- Longe da superfície, ecos falsos e condensação podem exigir proteção/filtragem adicionais.
- Se a geometria for alterada, o volume atual é recalculado com a nova configuração; leituras individuais históricas seguem inalteradas. Se houver necessidade futura de **auditoria do volume histórico**, guardar versões da configuração e resultados derivados no backend.
- Não utilizar o percentual estimado como única proteção contra transbordamento ou funcionamento a seco.

Consulte [Sensores](SENSORES_HORTA_DAS_FLORES.md), [Supabase](SUPABASE.md), [EMQX](EMQX_MQTT.md) e [Onboarding](ONBOARDING_USUARIOS_DISPOSITIVOS_SENSORES.md).
