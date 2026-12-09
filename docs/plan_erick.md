# Plan de Erick · bloques de las prácticas, ENTRADAS, FSM_JUEGO y TOP

> **Cómo usar este plan:** es el plan de **Erick Mollinedo Lara**. Se hace tarea por tarea
> y en orden, marcando las casillas (`- [ ]` → `- [x]`). Cada tarea termina con un commit de
> Erick. Las normas del grupo están en `docs/normas.md`. No toques ficheros de Iker ni de Paula.

**Objetivo:** dejar los bloques reutilizados listos para todos, hacer la parte de control
(botones y máquina de estados) y juntar todo en el TOP para probarlo en la placa.

**Arquitectura:** la tarea 0 copia los bloques de las prácticas, que usan los demás. Las
tareas 1 y 2 son independientes del resto. La tarea 3 necesita los módulos de Iker y de Paula
ya subidos a `main`.

**Herramientas:** VHDL-93, nvc (`bash sim/run.sh <modulo>`) o EDA Playground, git, GitHub y Vivado 2024.1.

**Diseño:** `docs/diseno.md`, secciones 2, 3, 4.0, 4.1, 4.8, 4.9 y 5. Las entidades de ahí se copian **tal cual**.

## Restricciones globales

- Puertos solo `std_logic` / `std_logic_vector`; por dentro `NUMERIC_STD`. Nada de `std_logic_arith`.
- `RESET_N` es activo a nivel bajo y asíncrono, como la FSM de la P3. Un pulso dura un único ciclo.
- Cada registro se declara con su valor de reset como valor inicial (`current_state : ESTADOS := ESPERA`), para que funcione sin pulsar CPU_RESET.
- `EDGEDTCTR` detecta el flanco de **subida** (`"011"`), es decir, al pulsar.
- FSM de Moore con 3 procesos, como en la P3.
- VHDL-93, comentarios sin tildes y testbench con la señal `fin` (diseño, sección 5).
- Placa Nexys 4 DDR; los pines se comprueban contra el `Nexys4DDR_Master.xdc` de clase.
- Cada problema que se resuelva (un testbench que falla, por qué y cómo se arregla) se apunta
  en `docs/problemas.md`. Es el apartado «Problemas resueltos» de la memoria y de la presentación.

## Puntos delicados (cada uno tiene su prueba en la tarea indicada)

1. **Botón mantenido pulsado:** da un solo pulso, sin repetición automática (tarea 1).
2. **Rebote corto:** un pulso más corto que `N_ANTIRREBOTE` no da pulso (tarea 1).
3. **`CHOQUE` fuera de JUEGO:** en ESPERA o en FIN no cambia el estado (tarea 2).
4. **BTNC durante la partida:** se ignora (tarea 2).
5. **Reset en mitad de la partida:** vuelve a ESPERA sin esperar al reloj (tarea 2).

---

### Tarea 0: repo y bloques de las prácticas

**Ficheros:**
- Crear: `src/synchrnzr.vhd`, `src/debouncer.vhd`, `src/edgedtctr.vhd` y `src/decoder.vhd`
- Crear: `sim/edgedtctr_tb.vhd`, `sim/debouncer_tb.vhd` y `sim/decoder_tb.vhd`

**Interfaces:**
- Produce: `SYNCHRNZR(CLK, ASYNC_IN; SYNC_OUT)`, `DEBOUNCER(generic N_CICLOS; CLK, SYNC_IN; DEB_OUT)`,
  `EDGEDTCTR(CLK, SYNC_IN; EDGE)` y `DECODER(code : 4 bits; led : 7 bits)`, con los mismos puertos que en las prácticas.

- [x] **Paso 1: copiar los bloques** de `../pracit2/src` (synchrnzr, edgedtctr y decoder) y de `../pracit3/src` (debouncer), con los cambios de la tabla de la sección 4.0 del diseño.
- [x] **Paso 2: copiar los testbenches** `../pracit2/sim/decoder_tb.vhd` y `../pracit3/sim/debouncer_tb.vhd`, y cambiar solo su final por el patrón `fin` + `report "<MODULO>: todas las pruebas OK"`. El de `decoder` no tiene reloj, así que solo lleva el `report` y el `wait`.
- [x] **Paso 3: escribir `sim/edgedtctr_tb.vhd`** con estos casos (antes de cambiar el patrón, para verlo fallar con el de la P2):
  - `sin_cambio`: entrada a `'0'` durante 5 ciclos → `EDGE = '0'` siempre.
  - `pulsar`: la entrada sube a `'1'` y se queda 10 ciclos → `EDGE` vale `'1'` **exactamente 1 ciclo**.
  - `soltar`: la entrada baja a `'0'` y se queda 10 ciclos → `EDGE = '0'` siempre (ya no detecta al soltar).
- [x] **Paso 4: ejecutar** `bash sim/run.sh decoder`, `bash sim/run.sh debouncer` y `bash sim/run.sh edgedtctr`.
  Resultado esperado: los tres terminan con su `... todas las pruebas OK`.
- [x] **Paso 5: un commit por bloque**, cada uno con su testbench si lo tiene:

```bash
git add src/synchrnzr.vhd
git commit -m "Añade el sincronizador de la práctica 2"
git add src/debouncer.vhd sim/debouncer_tb.vhd
git commit -m "Añade el antirrebote de la práctica 3 con su testbench"
git add src/edgedtctr.vhd sim/edgedtctr_tb.vhd
git commit -m "Añade el detector de flanco al pulsar con su testbench"
git add src/decoder.vhd sim/decoder_tb.vhd
git commit -m "Añade el decodificador de 7 segmentos de la práctica 2 con su testbench"
git pull --rebase && git push
```

- [x] **Paso 6: subir a GitHub e invitar** a Iker y a Paula como colaboradores del repo
  público. Pásales la URL para su apartado "Cómo empezar".

---

### Tarea 1: ENTRADAS

**Ficheros:**
- Crear: `src/entradas.vhd`
- Crear: `sim/entradas_tb.vhd`

**Interfaces:**
- Consume: los bloques de la tarea 0.
- Produce: `ENTRADAS(generic N_ANTIRREBOTE; CLK, BTN_IZQ, BTN_DER, BTN_INI; P_IZQ, P_DER, P_INI)`.
  `P_IZQ` y `P_DER` van a `COCHE` (Paula) y `P_INI` a `FSM_JUEGO`.

- [x] **Paso 1: escribir el testbench `entradas_tb`** (con `N_ANTIRREBOTE = 4`)

Cuenta los pulsos de cada salida con un proceso aparte (tres contadores en el testbench). Casos, en este orden:
- `reposo`: 50 ciclos sin pulsar → 0 pulsos en las tres salidas.
- `pulsar_izq`: `BTN_IZQ = '1'` durante 30 ciclos y luego `'0'` durante 20 → 1 pulso en `P_IZQ` y 0 en `P_DER` y `P_INI`.
  El pulso ya tiene que haber llegado antes de soltar (si llegara al soltar, el coche reaccionaría tarde).
- `ancho`: cada pulso de `P_IZQ` dura 1 ciclo (compruébalo en el proceso que cuenta).
- `otra_vez`: otra pulsación de `BTN_IZQ` igual → `P_IZQ` lleva 2 pulsos en total.
- `rebote`: `BTN_DER = '1'` durante 2 ciclos y `'0'` durante 20 → 0 pulsos en `P_DER`.
- `pulsar_der` y `pulsar_ini`: una pulsación de 30 ciclos de cada uno → 1 pulso en su salida.

- [x] **Paso 2: ejecutarlo y ver que falla**

Ejecuta: `bash sim/run.sh entradas`
Resultado esperado: error, porque todavía no existe `src/entradas.vhd`.

- [x] **Paso 3: escribir `src/entradas.vhd`**

Usa la entidad de `docs/diseno.md`, sección 4.1. Es estructural, como el `top` de la P3, pero
sin repetir código: los tres botones se juntan en un vector de 3 bits y un `for ... generate`
crea las tres cadenas `SYNCHRNZR → DEBOUNCER → EDGEDTCTR`, con sus señales intermedias
también en vectores. Los puertos de la entidad no cambian.

- [x] **Paso 4: ejecutarlo y ver que pasa**

Ejecuta: `bash sim/run.sh entradas`
Resultado esperado: `ENTRADAS: todas las pruebas OK`.

- [x] **Paso 5: commit**

```bash
git add src/entradas.vhd sim/entradas_tb.vhd
git commit -m "Añade el bloque de entradas con su testbench"
git pull --rebase && git push
```

---

### Tarea 2: FSM_JUEGO

**Ficheros:**
- Crear: `src/fsm_juego.vhd`
- Crear: `sim/fsm_juego_tb.vhd`

**Interfaces:**
- Consume: `P_INI` (tarea 1) y `CHOQUE` (de `COCHE`, de Paula). En el testbench los mueves tú.
- Produce: `REINICIAR`, `EN_JUEGO`, `MODO_PUNTOS` y `LED_ESTADO(2 downto 0)`, según la tabla de la sección 4.8.

- [ ] **Paso 1: escribir el testbench `fsm_juego_tb`**

Las salidas se escriben como (REINICIAR, EN_JUEGO, MODO_PUNTOS, LED_ESTADO). Casos, en este orden:
- `reset`: con `RESET_N = '0'` → ESPERA = (1, 0, 0, `"001"`).
- `choque_en_espera`: `CHOQUE = '1'` durante 3 ciclos → sigue en ESPERA.
- `empezar`: un pulso de `P_INI` → JUEGO = (0, 1, 0, `"010"`) después del flanco.
- `ini_en_juego`: otro pulso de `P_INI` → sigue en JUEGO.
- `chocar`: `CHOQUE = '1'` durante 1 ciclo → FIN = (0, 0, 1, `"100"`).
- `quedarse_en_fin`: `CHOQUE` vuelve a `'0'` y pasan 5 ciclos → sigue en FIN; `CHOQUE = '1'` otra vez → sigue en FIN.
- `volver`: un pulso de `P_INI` → ESPERA.
- `reset_en_juego`: `P_INI` para ir a JUEGO y luego `RESET_N = '0'` → ESPERA 1 ns después, sin flanco de reloj.

- [ ] **Paso 2: ejecutarlo y ver que falla**

Ejecuta: `bash sim/run.sh fsm_juego`
Resultado esperado: error, porque todavía no existe `src/fsm_juego.vhd`.

- [ ] **Paso 3: escribir `src/fsm_juego.vhd`**

Usa la entidad de `docs/diseno.md`, sección 4.8, con los 3 procesos de la P3 (`state_register`,
`nextstate_decod` y `output_decod`) y el tipo `type ESTADOS is (ESPERA, JUEGO, FIN);`.

- [ ] **Paso 4: ejecutarlo y ver que pasa**

Ejecuta: `bash sim/run.sh fsm_juego`
Resultado esperado: `FSM_JUEGO: todas las pruebas OK`.

- [ ] **Paso 5: commit**

```bash
git add src/fsm_juego.vhd sim/fsm_juego_tb.vhd
git commit -m "Añade la maquina de estados del juego con su testbench"
git pull --rebase && git push
```

---

### Tarea 3: TOP, restricciones y prueba en la placa

Empieza cuando estén en `main` los módulos de Iker (`temporizador`, `marcador` y `pantalla`)
y de Paula (`lfsr`, `carretera` y `coche`), todos con su testbench en verde.

**Ficheros:**
- Crear: `src/top.vhd`
- Crear: `sim/top_tb.vhd`
- Crear: `constraints/top.xdc`

**Interfaces:**
- Consume: todas las entidades de la sección 4 del diseño, con sus puertos exactos.
- Produce: `TOP`, la entidad de la sección 4.9, que es la que se sintetiza.

- [ ] **Paso 1: escribir el testbench `top_tb`** (con `N_ANTIRREBOTE = 4`, `CICLOS_MS = 2` y `CICLOS_REFR = 3`)

Es una prueba de humo de todo junto. Casos, en este orden:
- `espera`: después del reset, `LED = "001"`. Cuando `AN = "11101111"` (dígito 4, carril 3), `DP = '0'`: el coche se ve en el centro.
- `empezar`: `SW = "11"` y BTNC pulsado 30 ciclos → `LED = "010"`.
- `mover`: BTNL pulsado 30 ciclos → cuando `AN = "11011111"` (dígito 5, carril 2), `DP = '0'`.
- `chocar`: sin tocar nada más, antes de 200 pasos (100 000 ciclos) → `LED = "100"`. Cuando `AN = "11111110"`, `SEG /= "1111111"`, porque se ven las unidades de los puntos.
- `reiniciar`: BTNC → `LED = "001"`; BTNC otra vez → `LED = "010"`.

- [ ] **Paso 2: ejecutarlo y ver que falla**

Ejecuta: `bash sim/run.sh top`
Resultado esperado: error, porque todavía no existe `src/top.vhd`.

- [ ] **Paso 3: escribir `src/top.vhd` y `constraints/top.xdc`**

El TOP es estructural, con las conexiones de la tabla de la sección 3 y los dos `SYNCHRNZR` de `SW`.
El `.xdc` lleva los pines de la sección 4.9, cada uno con su comentario (`# BTNL`, `# CA`, ...),
como en `../pracit3/constraints/top.xdc`.

- [ ] **Paso 4: ejecutarlo y ver que pasa**

Ejecuta: `bash sim/run.sh top`
Resultado esperado: `TOP: todas las pruebas OK`.

- [ ] **Paso 5: comprobar los pines** contra el `Nexys4DDR_Master.xdc` de clase, línea por línea.

- [ ] **Paso 6: Vivado.** Crea el proyecto fuera del repo o en `vivado/` (está en `.gitignore`)
  y añade todos los `src/*.vhd` y `constraints/top.xdc`, con `TOP` como entidad superior.
  Después: síntesis, implementación, bitstream y programar la placa. Resultado esperado: sin errores.

- [ ] **Paso 7: probar en la placa** y apuntar el resultado de cada punto:
  - Al encender o con CPU_RESET: LD0 encendido, carretera recta y el punto del coche en el 4.º dígito empezando por la izquierda.
  - BTNC: LD1 y la carretera empieza a bajar y a girar.
  - BTNL y BTNR: el coche se mueve un carril por pulsación.
  - SW1–SW0: cambian la velocidad (la siguiente partida va más rápida o más lenta).
  - Al chocar: LD2 y los puntos en los 4 dígitos de la derecha.
  - BTNC dos veces: partida nueva.

- [ ] **Paso 8: commit**

```bash
git add src/top.vhd sim/top_tb.vhd constraints/top.xdc
git commit -m "Añade el top, las restricciones de la Nexys 4 DDR y la prueba conjunta"
git pull --rebase && git push
```

---

### Tarea 4: memoria

- [ ] Monta la memoria en Overleaf (con el preámbulo de las memorias de las prácticas):
  introducción, requisitos de la oferta, diagrama de bloques (sección 3 del diseño), tus
  apartados (bloques reutilizados, ENTRADAS, FSM_JUEGO con su diagrama de estados, TOP y la
  prueba en la placa) y los apartados que te pasen Iker y Paula.

### Después: ampliación (cuando la base funcione en la placa)

**Vidas o tipos de coche:** varias vidas en los LEDs antes del FIN, o coches que se comportan
distinto. La concretamos entre los tres, junto con las ampliaciones de Iker y Paula.
