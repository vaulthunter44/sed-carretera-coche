# Plan de Paula · LFSR, CARRETERA y COCHE

> **Cómo usar este plan:** es el plan de **Paula Verdejo Rodríguez**. Se hace tarea por tarea
> y en orden, marcando las casillas (`- [ ]` → `- [x]`). Cada tarea termina con un commit de
> Paula. Las normas del grupo están en `docs/normas.md`. No toques ficheros de Erick ni de Iker.

**Objetivo:** el generador pseudoaleatorio, la carretera que baja y gira, y el coche con la detección del choque.

**Arquitectura:** tres entidades independientes. `LFSR` da 2 bits aleatorios en cada ciclo,
`CARRETERA` guarda las tres filas y las baja con cada `TICK_PASO`, y `COCHE` guarda el carril
del coche y calcula `CHOQUE` comparándolo con la fila de cerca.

**Herramientas:** VHDL-93, nvc (`bash sim/run.sh <modulo>`) o EDA Playground, y git.

**Diseño:** `docs/diseno.md`, secciones 2, 4.5, 4.6, 4.7 y 5. Las entidades de ahí se copian **tal cual**.

## Cómo empezar (una sola vez)

```bash
git clone <url del repo que os pase Erick>
cd trabajo_vhdl
git config user.name "Paula Verdejo Rodríguez"
git config user.email "<tu correo>"
brew install nvc        # si no lo tienes; si no, usa EDA Playground
```
Después lee `docs/normas.md` y empieza por la tarea 1.

## Restricciones globales

- Puertos solo `std_logic` / `std_logic_vector`; por dentro `NUMERIC_STD`. Nada de `std_logic_arith`.
- `RESET_N` es activo a nivel bajo y asíncrono. `REINICIAR` es un nivel síncrono y tiene prioridad sobre todo lo demás.
- Cada registro se declara con su valor de reset como valor inicial (`:= x"ACE1"`, `:= 2`, `:= 3`), para que funcione sin pulsar CPU_RESET.
- Carriles 0..7 (0 = izquierda). `ANCHO = 3` por defecto, `IZQ_MIN = 1`, `IZQ_MAX = 7 - ANCHO`, carretera inicial `IZQ = 2` y coche inicial en el carril 3.
- VHDL-93, comentarios sin tildes y testbench con la señal `fin` (diseño, sección 5).
- Estímulos en el flanco de bajada y comprobaciones después del de subida. Las salidas combinacionales (`CHOQUE`) se comprueban 1 ns después de cambiar la entrada.

## Puntos delicados (cada uno tiene su prueba en la tarea indicada)

0. **Arranque sin reset:** si `r` empezara en `x"0000"`, el LFSR se quedaría a cero y la carretera no giraría nunca en la placa (tarea 1, caso `arranque`).
1. **Carretera en el límite:** con `IZQ = IZQ_MAX` y un giro a la derecha se queda en `IZQ_MAX`; con `IZQ = IZQ_MIN` y un giro a la izquierda se queda en `IZQ_MIN` (tarea 2).
2. **`REINICIAR` y `TICK_PASO` a la vez:** gana `REINICIAR` (tarea 2).
3. **Los dos botones a la vez:** el coche no se mueve (tarea 3).
4. **Coche en los extremos:** en el carril 0, `P_IZQ` no lo mueve; en el 7, `P_DER` tampoco (tarea 3).
5. **Choque justo en los bordes:** asfalto 2..4 → carril 1 choca, 2 no, 4 no, 5 choca (tarea 3).

---

### Tarea 1: LFSR

**Ficheros:**
- Crear: `src/lfsr.vhd`
- Crear: `sim/lfsr_tb.vhd`

**Interfaces:**
- Consume: nada.
- Produce: `LFSR(CLK, RESET_N; ALEATORIO : out std_logic_vector(1 downto 0))`, que usa `CARRETERA` en el TOP.

- [ ] **Paso 1: escribir el testbench `lfsr_tb`**

Casos, en este orden:
- `arranque`: con `RESET_N = '1'` **desde el principio** (sin reset), a 1 ns `ALEATORIO = "01"`
  y, después del primer flanco de subida, `"11"`. Así se comprueba que `r` empieza en `x"ACE1"` y no en cero.
- `reset`: con `RESET_N = '0'` → `ALEATORIO = "01"` (la semilla `x"ACE1"` acaba en `01`).
- `secuencia`: suelta el reset en un flanco de bajada. Después de cada flanco de subida,
  `ALEATORIO` tiene que valer, en orden: `"11"`, `"11"`, `"11"`, `"10"`, `"00"`, `"01"`, `"10"`
  (los estados son `x"59C3"`, `x"B387"`, `x"670F"`, `x"CE1E"`, `x"9C3C"`, `x"3879"` y `x"70F2"`).
- `cubre_todo`: en 200 ciclos aparecen los cuatro valores `"00"`, `"01"`, `"10"` y `"11"`, cada uno al menos una vez.
- `reset_otra_vez`: `RESET_N = '0'` a mitad de la simulación → `ALEATORIO = "01"` sin esperar al reloj (es asíncrono).

- [ ] **Paso 2: ejecutarlo y ver que falla**

Ejecuta: `bash sim/run.sh lfsr`
Resultado esperado: error, porque todavía no existe `src/lfsr.vhd`.

- [ ] **Paso 3: escribir `src/lfsr.vhd`**

Usa la entidad de `docs/diseno.md`, sección 4.5: registro `r` de 16 bits, semilla `x"ACE1"`
en el reset, `r <= r(14 downto 0) & (r(15) xor r(13) xor r(12) xor r(10))` en cada flanco
y `ALEATORIO <= r(1 downto 0)`.

- [ ] **Paso 4: ejecutarlo y ver que pasa**

Ejecuta: `bash sim/run.sh lfsr`
Resultado esperado: `LFSR: todas las pruebas OK` y ningún `assert` fallado.

- [ ] **Paso 5: commit**

```bash
git add src/lfsr.vhd sim/lfsr_tb.vhd
git commit -m "Añade el LFSR de 16 bits con su testbench"
git pull --rebase && git push
```

---

### Tarea 2: CARRETERA

**Ficheros:**
- Crear: `src/carretera.vhd`
- Crear: `sim/carretera_tb.vhd`

**Interfaces:**
- Consume: `ALEATORIO(1 downto 0)` del LFSR (en el testbench lo mueves tú) y `TICK_PASO` y `REINICIAR` (en el testbench, pulsos y niveles a mano).
- Produce: `IZQ_LEJOS`, `IZQ_MEDIO` e `IZQ_CERCA` (3 bits cada una), que usan `PANTALLA` (Iker) y `COCHE`.

- [ ] **Paso 1: escribir el testbench `carretera_tb`** (con `ANCHO = 3`)

Las filas se escriben como (lejos, medio, cerca). Casos, en este orden:
- `reset`: con `RESET_N = '0'` → (2, 2, 2).
- `sin_paso`: 10 ciclos con `ALEATORIO = "10"` y `TICK_PASO = '0'` → sigue en (2, 2, 2).
- `derecha`: tres pulsos de `TICK_PASO` con `ALEATORIO = "10"` → después de cada uno: (3, 2, 2), (4, 3, 2) y **(4, 4, 3)**: lejos no pasa de `IZQ_MAX = 4`.
- `recta`: un pulso con `"00"` → (4, 4, 4); otro con `"11"` → (4, 4, 4).
- `izquierda`: cuatro pulsos con `"01"` → (3, 4, 4), (2, 3, 4), (1, 2, 3) y **(1, 1, 2)**: lejos no baja de `IZQ_MIN = 1`.
- `reiniciar_gana`: `REINICIAR = '1'` y `TICK_PASO = '1'` en el mismo ciclo → (2, 2, 2).
- `reiniciar_nivel`: con `REINICIAR = '1'` mantenido, tres pulsos de `TICK_PASO` con `"10"` → sigue en (2, 2, 2).

- [ ] **Paso 2: ejecutarlo y ver que falla**

Ejecuta: `bash sim/run.sh carretera`
Resultado esperado: error, porque todavía no existe `src/carretera.vhd`.

- [ ] **Paso 3: escribir `src/carretera.vhd`**

Usa la entidad de `docs/diseno.md`, sección 4.6. Las tres filas se guardan como
`unsigned(2 downto 0)` o `natural range 0 to 7`, con las constantes `IZQ_MIN = 1`,
`IZQ_MAX = 7 - ANCHO` e `IZQ_INICIO = 2`.

- [ ] **Paso 4: ejecutarlo y ver que pasa**

Ejecuta: `bash sim/run.sh carretera`
Resultado esperado: `CARRETERA: todas las pruebas OK`.

- [ ] **Paso 5: commit**

```bash
git add src/carretera.vhd sim/carretera_tb.vhd
git commit -m "Añade la carretera de tres filas con su testbench"
git pull --rebase && git push
```

---

### Tarea 3: COCHE y choque

**Ficheros:**
- Crear: `src/coche.vhd`
- Crear: `sim/coche_tb.vhd`

**Interfaces:**
- Consume: `P_IZQ` y `P_DER` (pulsos de `ENTRADAS`, de Erick), `EN` y `REINICIAR` (de `FSM_JUEGO`) e `IZQ_CERCA` (de `CARRETERA`). En el testbench los mueves tú.
- Produce: `CARRIL(2 downto 0)` para `PANTALLA` y `CHOQUE` para `FSM_JUEGO`.

- [ ] **Paso 1: escribir el testbench `coche_tb`** (con `ANCHO = 3`)

Casos, en este orden (empieza con `IZQ_CERCA = 2`, es decir, asfalto en 2..4):
- `reset`: con `RESET_N = '0'` → `CARRIL = 3`.
- `sin_en`: `EN = '0'` y un pulso de `P_DER` → `CARRIL = 3`.
- `mover`: `EN = '1'`. Un pulso de `P_DER` → 4; uno de `P_IZQ` → 3.
- `dos_a_la_vez`: `P_IZQ` y `P_DER` en el mismo ciclo → `CARRIL = 3`.
- `tope_izquierda`: cinco pulsos de `P_IZQ` → 2, 1, 0, 0, 0.
- `tope_derecha`: nueve pulsos de `P_DER` → 1, 2, 3, 4, 5, 6, 7, 7, 7.
- `choque_bordes`: con `IZQ_CERCA = 2`, lleva el coche a cada carril y mira `CHOQUE` 1 ns después:
  carril 1 → `'1'`, carril 2 → `'0'`, carril 4 → `'0'`, carril 5 → `'1'`.
- `choque_derecha`: con `IZQ_CERCA = 4` (asfalto 4..6): carril 6 → `'0'`, carril 7 → `'1'`.
- `choque_sin_en`: `EN = '0'`, coche en el carril 3 e `IZQ_CERCA = 4` → `CHOQUE = '1'` (no depende de `EN`).
- `reiniciar`: `REINICIAR = '1'` durante un ciclo → `CARRIL = 3`.

- [ ] **Paso 2: ejecutarlo y ver que falla**

Ejecuta: `bash sim/run.sh coche`
Resultado esperado: error, porque todavía no existe `src/coche.vhd`.

- [ ] **Paso 3: escribir `src/coche.vhd`**

Usa la entidad de `docs/diseno.md`, sección 4.7. El carril es un registro y `CHOQUE` una
asignación concurrente (combinacional), escrita con enteros (`to_integer`) para que
`IZQ_CERCA + ANCHO - 1` no se desborde en 3 bits.

- [ ] **Paso 4: ejecutarlo y ver que pasa**

Ejecuta: `bash sim/run.sh coche`
Resultado esperado: `COCHE: todas las pruebas OK`.

- [ ] **Paso 5: commit**

```bash
git add src/coche.vhd sim/coche_tb.vhd
git commit -m "Añade el coche y la deteccion de choque con su testbench"
git pull --rebase && git push
```

---

### Tarea 4: tu parte de la memoria

- [ ] Escribe un apartado por módulo (LFSR, CARRETERA y COCHE): qué hace, su entidad, cómo
  funciona por dentro y la captura de las ondas de su testbench
  (`bash sim/run.sh <modulo> --ondas` y ábrelo con GTKWave, o EPWave en EDA Playground).
  Pásaselo a Erick, que junta la memoria en Overleaf.

### Después: ampliación (cuando la base funcione en la placa)

**Niveles de dificultad:** la anchura de la carretera se elige con interruptores. La
concretamos entre los tres cuando el TOP funcione, porque cambia puertos del contrato.
