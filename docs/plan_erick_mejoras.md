# Plan de Erick · mejoras: vidas, teclado e integración de las seis

> **Cómo usar este plan:** es el plan de **Erick Mollinedo Lara** para las mejoras de
> `docs/ampliaciones.md`. Se hace tarea por tarea, marcando las casillas (`- [ ]` → `- [x]`).
> Las tareas 1 a 4 se pueden hacer ya. Las demás, y los pasos que necesitan la placa, dicen al
> principio a qué esperan. No toques ficheros de Iker ni de Paula.

**Objetivo:** dejar hechas y probadas las dos mejoras de Erick (vidas con pausa y reaparición, y
teclado USB) y el `TOP` listo para integrar las seis, de una en una, en la placa.

**Arquitectura:** cada mejora va en su propia rama.
- `mejora-vidas` sale de `main`.
- `mejora-teclado` sale de `mejora-vidas`, para poder probar las dos en la misma sesión de laboratorio.
- Las mejoras de Iker y Paula llegan en sus ramas. Erick añade ahí el cambio del `TOP` y del
  `.xdc`, prueba la mejora en la placa y la fusiona con `main`.

**Herramientas:** VHDL-93, nvc (`bash sim/run.sh <modulo>`), git, GitHub y Vivado 2024.1, con la Nexys 4 DDR.

**Diseño:** `docs/ampliaciones.md`. En lo que cambia, manda sobre `docs/diseno.md`. Las
entidades de su sección 4 se copian **tal cual**.

## Restricciones globales

- **Lo que sigue valiendo de `plan_erick.md`:**
  - puertos `std_logic` / `std_logic_vector` y `NUMERIC_STD` por dentro;
  - nada de `std_logic_arith`;
  - nada de VHDL-2008: ni leer un puerto `out`, ni `to_string`, ni `process(all)`, ni el `xor`
    de un vector entero.
- **Registros:** `RESET_N` es asíncrono y activo a nivel bajo. Cada registro se declara con su
  valor de reset como valor inicial.
- **FSM:** de Moore, con 3 procesos, como en la P3.
- **Comentarios:** en castellano y sin tildes dentro de los `.vhd`.
- **Testbench:** con la señal `fin`, `assert ... severity failure` y
  `report "<MODULO>: todas las pruebas OK"` al final.
- **Ramas:** una rama por mejora. El orden de fusión con `main` es: vidas, velocidad, récord y
  RGB, teclado, dificultad y acelerómetro (ampliaciones, sección 6). Solo se fusiona después de
  probarla en la placa.
- **Ponerse al día con `main`:** con `git merge main`. Nada de `rebase` ni de `push --force` en
  ramas que ya están en GitHub.
- **Pines nuevos:** con `IOSTANDARD LVCMOS33`, y comprobados contra el `Nexys4DDR_Master.xdc` de clase.
- **Problemas:** cada problema que se resuelva se apunta en `docs/problemas.md`.

## Puntos delicados (cada uno tiene su prueba en la tarea indicada)

1. **Segunda partida.** Después de FIN, la partida nueva empieza otra vez con 3 vidas.
   Pruebas: `segunda_partida` en la tarea 1 y `reiniciar` en la tarea 2.
2. **Choque largo.** Un `CHOQUE` que dura varios ciclos quita una sola vida.
   Prueba: `choque_largo` en la tarea 1.
3. **Tecla mantenida.** El teclado repite el código, pero sale un solo pulso hasta que se suelta.
   La siguiente pulsación da otro pulso. Prueba: `mantener` en la tarea 3.
4. **Trama cortada o mal recibida.** La siguiente trama buena se lee bien.
   Pruebas: `timeout` y `paridad_mal` en la tarea 3.
5. **Soltar teclas y teclas que no son nuestras.** No dan pulso:
   - soltar una flecha (`E0 F0 6B`);
   - soltar Enter (`F0 5A`);
   - una letra (`1C`);
   - el 4 del teclado numérico (`6B` sin `E0`).

   Pruebas: `soltar_izq` y `otra_tecla` en la tarea 3.

## Comprobar que el TOP elabora sin la base de Iker y Paula

Mientras Iker y Paula no suban sus módulos, `bash sim/run.sh top` no puede funcionar. Para
comprobar al menos que el `TOP` y `top_tb` encajan con el contrato:

1. Fuera del repo, en `../stubs/`, se crea un fichero por cada módulo que falte (`temporizador`,
   `marcador`, `pantalla`, `lfsr`, `carretera` y `coche`).
2. Cada fichero lleva su `entity` copiada tal cual de `docs/diseno.md` y una arquitectura vacía:
   `architecture stub of <ENTIDAD> is begin end stub;`.
3. Desde la raíz del repo:

```bash
mkdir -p sim/build && cd sim/build && rm -rf work
nvc --std=1993 -a ../../../stubs/*.vhd \
  ../../src/synchrnzr.vhd ../../src/debouncer.vhd ../../src/edgedtctr.vhd \
  ../../src/decoder.vhd ../../src/entradas.vhd ../../src/fsm_juego.vhd \
  ../../src/top.vhd ../top_tb.vhd
nvc --std=1993 -e top_tb
cd ../..
```

Resultado esperado: termina sin errores. Elaborar no ejecuta nada; la prueba de verdad es `bash sim/run.sh top`.

---

### Tarea 1: FSM_JUEGO con vidas, pausa y reaparición

**Rama:** `git checkout main && git pull && git checkout -b mejora-vidas`

**Ficheros:**
- Modificar: `src/fsm_juego.vhd`
- Modificar: `sim/fsm_juego_tb.vhd`

**Interfaces:**
- Produce: `FSM_JUEGO(generic CICLOS_PAUSA; CLK, RESET_N, P_INI, CHOQUE; REINICIAR, REAPARECER,
  EN_JUEGO, MODO_PUNTOS, LED_VIDAS(2 downto 0))`, la entidad de ampliaciones 4.1. `LED_ESTADO` desaparece.

- [x] **Paso 1: reescribir el testbench `fsm_juego_tb`** (con `CICLOS_PAUSA = 8`)

Las salidas se juntan en un vector (REINICIAR, REAPARECER, EN_JUEGO, MODO_PUNTOS, LED_VIDAS):

```vhdl
constant S_ESPERA : std_logic_vector(6 downto 0) := "1000" & "111";
constant S_JUEGO3 : std_logic_vector(6 downto 0) := "0010" & "111";
constant S_JUEGO2 : std_logic_vector(6 downto 0) := "0010" & "011";
constant S_JUEGO1 : std_logic_vector(6 downto 0) := "0010" & "001";
constant S_PAUSA2 : std_logic_vector(6 downto 0) := "0100" & "011";
constant S_PAUSA1 : std_logic_vector(6 downto 0) := "0100" & "001";
constant S_FIN    : std_logic_vector(6 downto 0) := "0001" & "000";
```

- **Procedimientos que se conservan:** `esperar_ciclos`, `pulso_ini` y `comprobar` (ahora de 7 bits).
- **Procedimientos nuevos:**
  - `esperar_salidas(esperado, max_ciclos, mensaje)`: como `esperar_led` de `top_tb`.
  - `medir_pausa(pausa, despues, mensaje)`:
    - se llama con las salidas ya en `pausa`, que cuenta como el ciclo 1;
    - cuenta los flancos de bajada hasta que las salidas cambian, con un máximo de 100;
    - comprueba que la cuenta es exactamente `CICLOS_PAUSA` y que después las salidas valen `despues`.

Casos, en este orden:
- `reset`: con `RESET_N = '0'` y `P_INI = '1'` → `S_ESPERA`. Al soltar el reset, sigue en `S_ESPERA`.
- `choque_en_espera`: `CHOQUE = '1'` durante 3 ciclos → `S_ESPERA`.
- `empezar`:
  - `P_INI = '1'`, y 1 ns después sigue en `S_ESPERA` (es de Moore);
  - después del flanco de subida → `S_JUEGO3`.
- `ini_en_juego`: un pulso de `P_INI` → `S_JUEGO3`.
- `chocar_1`: `CHOQUE` durante 1 ciclo → `S_PAUSA2`.
- `pausa_1`: `medir_pausa(S_PAUSA2, S_JUEGO2, ...)`.
- `choque_largo`: `CHOQUE` durante 3 ciclos seguidos → `S_PAUSA1` en los tres. Se pierde una sola vida.
- `ini_en_pausa`: `CHOQUE` a `'0'` y un pulso de `P_INI` → sigue en `S_PAUSA1`.
  Después, `esperar_salidas(S_JUEGO1, CICLOS_PAUSA, ...)`.
- `chocar_3`: `CHOQUE` durante 1 ciclo → `S_FIN`.
- `quedarse_en_fin`: después de 5 ciclos sigue en `S_FIN`. Con `CHOQUE` otra vez, sigue en `S_FIN`.
- `volver`: un pulso de `P_INI` → `S_ESPERA`.
- `segunda_partida`: un pulso de `P_INI` → `S_JUEGO3`, otra vez con 3 vidas.
- `reset_en_pausa`:
  - `CHOQUE` durante 1 ciclo → `S_PAUSA2`;
  - `RESET_N = '0'` → `S_ESPERA` 1 ns después, sin flanco;
  - se suelta el reset y un pulso de `P_INI` → `S_JUEGO3`.

- [x] **Paso 2: escribir `src/fsm_juego.vhd`**

**Estructura:**
- La entidad es la de ampliaciones 4.1.
- Se mantienen los 3 procesos y se usa `type ESTADOS is (ESPERA, JUEGO, PAUSA, FIN);`.

**Registros** (todos con reset asíncrono y valor inicial = valor de reset):
- `current_state := ESPERA`.
- `vidas : unsigned(1 downto 0) := "11"`:
  - vale 3 en ESPERA;
  - baja 1 en el flanco en que se sale de JUEGO por un `CHOQUE`.
- `cuenta_pausa : natural range 0 to CICLOS_PAUSA - 1 := 0`:
  - sube 1 por ciclo solo si `current_state` y `next_state` son los dos PAUSA;
  - en cualquier otro caso vuelve a 0. Si no, al salir de la pausa se pasaría del rango.

**`nextstate_decod`:**
- En JUEGO, con `CHOQUE = '1'`: va a PAUSA si `vidas > 1`, o a FIN si `vidas = 1`.
- En PAUSA: vuelve a JUEGO cuando `cuenta_pausa = CICLOS_PAUSA - 1`.
- `P_INI` en PAUSA no hace nada.

**`output_decod`:**
- Las salidas siguen la tabla de 4.1 y dependen solo de `current_state` y de `vidas`.
- En JUEGO y PAUSA, `LED_VIDAS` va según `vidas`: 3 → `"111"`, 2 → `"011"`, 1 → `"001"`.
- En ESPERA, `LED_VIDAS` vale `"111"`, y en FIN, `"000"`.

**Comentario de la cabecera:** se actualiza con el diagrama nuevo:
`ESPERA → JUEGO ⇄ PAUSA → FIN → ESPERA`.

- [x] **Paso 3: ejecutarlo**

Ejecuta: `bash sim/run.sh fsm_juego`
Resultado esperado: `FSM_JUEGO: todas las pruebas OK`.

- [x] **Paso 4: commit**

```bash
git add src/fsm_juego.vhd sim/fsm_juego_tb.vhd
git commit -m "Añade las vidas y la pausa a la máquina de estados"
git push -u origin mejora-vidas
```

---

### Tarea 2: las vidas en el TOP

**Rama:** `mejora-vidas`

**Ficheros:**
- Modificar: `src/top.vhd`
- Modificar: `sim/top_tb.vhd`
- Modificar: `constraints/top.xdc` (solo el comentario de LD0–LD2)

**Interfaces:**
- Consume: `FSM_JUEGO` de la tarea 1.
- Produce:
  - el genérico nuevo `CICLOS_PAUSA : positive := 100_000_000` en `TOP`;
  - las señales `reaparecer` y `reiniciar_pista`, que usan las tareas siguientes.

- [x] **Paso 1: cambiar `top_tb`** (y añadir `CICLOS_PAUSA => 200` a los genéricos)

**Constantes:** `LED_3V = "111"`, `LED_2V = "011"`, `LED_1V = "001"` y `LED_0V = "000"`.
Sustituyen a `LED_ESPERA`, `LED_JUEGO` y `LED_FIN`.

**Por qué 200 ciclos de pausa:** una vuelta de los 8 dígitos son 24 ciclos, así que la pausa da
tiempo a ver la reaparición en los displays.

Casos, en este orden:
- `espera`: `LED = "111"`. Con `AN = "11101111"` (dígito 4), `DP = '0'`.
- `empezar` y `mover`:
  - `SW = "11"`, se pulsa BTNC y luego BTNL;
  - con `AN = "11011111"` (dígito 5), `DP = '0'`;
  - el coche solo se mueve en JUEGO, así que esto también prueba que la partida empezó;
  - se quita la comprobación de `LED` después de BTNC: en ESPERA y en JUEGO, `LED` vale `"111"`.
- `primer_choque`: `esperar_led("011", 100_000, ...)`.
- `reaparecer`:
  - se esperan 30 ciclos (más de una vuelta de los displays) y después `esperar_digito(AN_CARRIL_3, ...)`;
  - `DP = '0'`: el coche ha vuelto al centro durante la pausa.
- `sin_vidas`:
  - `esperar_led("001", 100_000, ...)` y después `esperar_led("000", 100_000, ...)`;
  - con `AN = "11111110"`, `SEG /= "1111111"`.
- `reiniciar`:
  - BTNC → `LED = "111"`;
  - BTNC otra vez → `esperar_led("011", 100_000, ...)`. Si la segunda partida no empezara
    con 3 vidas, nunca se vería `"011"`.

- [x] **Paso 2: cambiar `src/top.vhd`**

- **Genérico** `CICLOS_PAUSA : positive := 100_000_000` (1 s), que se pasa a `FSM_JUEGO`.
- **Componente `FSM_JUEGO`:** con la entidad de 4.1. Se conecta `LED_VIDAS => LED` y `REAPARECER => reaparecer`.
- **Señal `reiniciar_pista`:**
  - `reiniciar_pista <= reiniciar or reaparecer;`, que va al `REINICIAR` de `CARRETERA` y de `COCHE`;
  - VHDL-93 no admite expresiones en un `port map`, por eso hace falta la señal;
  - `MARCADOR` y `TEMPORIZADOR` siguen con `reiniciar`: así los puntos y la velocidad se
    mantienen después de la reaparición.
- **Comentarios:**
  - en la cabecera, `FSM_JUEGO -> estado, vidas y pausa`;
  - en el puerto `LED`, `vidas que quedan`;
  - en `top.xdc`, el comentario de LD0–LD2 pasa a `vidas que quedan`.

- [x] **Paso 3: comprobar que elabora** con el método del principio del plan.
  Resultado esperado: sin errores.

- [x] **Paso 4: commit**

```bash
git add src/top.vhd sim/top_tb.vhd constraints/top.xdc
git commit -m "Conecta las vidas en el top"
git push
```

> **Cambio después de la revisión (16-12-2026):**
> - En `reaparecer` se mira también que la carretera esté recta: con `AN = "11111011"`
>   (carril 5), `SEG = "0110110"`.
> - El coche choca en el carril 2, para que se note que vuelve al 3.
>
> Sin esto, la prueba pasaba aunque `REAPARECER` no llegara a ningún sitio (`docs/problemas.md`, problema 3).

- [ ] **Paso 5: probarlo de verdad.** Este paso espera a que la base funcione en la placa (la
  tarea 3 de `plan_erick.md`).
  1. Ejecuta `git checkout mejora-vidas && git merge main` y después `bash sim/run.sh top`.
     Resultado esperado: `TOP: todas las pruebas OK`.
  2. Haz `git push`.

- [ ] **Paso 6: Vivado y placa.** Apunta el resultado de cada punto:
  - Al encender: LD0–LD2 encendidos y el coche en el centro.
  - Primer choque:
    - se apaga LD2;
    - la carretera se queda recta 1 s con el coche en el centro;
    - después sigue a la misma velocidad.
  - BTNC durante la pausa: no hace nada.
  - Tercer choque: los tres LEDs apagados y los puntos en los displays.
  - BTNC dos veces: partida nueva con los tres LEDs encendidos.

- [ ] **Paso 7: fusionar**

```bash
git checkout main && git pull && git merge mejora-vidas && git push
```

---

### Tarea 3: TECLADO

**Rama:** `git checkout mejora-vidas && git checkout -b mejora-teclado`

**Ficheros:**
- Crear: `src/teclado.vhd`
- Crear: `sim/teclado_tb.vhd`
- Modificar: `sim/run.sh`. Añade al `case` la línea `teclado) deps="synchrnzr" ;;`.

**Interfaces:**
- Consume: `SYNCHRNZR(CLK, ASYNC_IN; SYNC_OUT)`.
- Produce: `TECLADO(generic TIMEOUT_CICLOS; CLK, RESET_N, PS2_CLK, PS2_DATA; K_IZQ, K_DER, K_INI)`,
  la entidad de ampliaciones 4.6. Cada `K_*` es un pulso de un ciclo.

- [x] **Paso 1: escribir el testbench `teclado_tb`** (con `TIMEOUT_CICLOS = 100`)

**Generador de tramas** (en el testbench):
- `procedure enviar_byte(constant b : std_logic_vector(7 downto 0); constant paridad_bien : boolean)`.
- Manda 11 bits:
  - el inicio, `'0'`;
  - `b(0)` … `b(7)`;
  - la paridad impar, o la contraria si `paridad_bien = false`;
  - la parada, `'1'`.
- Cada bit:
  - `PS2_DATA` cambia con `PS2_CLK = '1'`;
  - 10 ciclos después, `PS2_CLK = '0'` durante 10 ciclos;
  - después vuelve a `'1'`.
- Después de la trama, deja 30 ciclos de reposo con las dos líneas a `'1'`.
- `procedure enviar_bits(n)` manda solo los `n` primeros bits de una trama.

**Contador de pulsos:** un proceso aparte cuenta los pulsos en `n_izq`, `n_der` y `n_ini`, y
comprueba que cada pulso dura 1 ciclo, como en `entradas_tb`.

Casos, en este orden. Entre paréntesis va la cuenta acumulada (izq, der, ini) que se comprueba al final de cada uno:
- `reposo`: 100 ciclos con las líneas a `'1'` → (0, 0, 0).
- `flecha_izq`: `E0 6B` → (1, 0, 0).
- `soltar_izq`: `E0 F0 6B` → (1, 0, 0).
- `flecha_der`: `E0 74` y `E0 F0 74` → (1, 1, 0).
- `enter`: `5A` y `F0 5A` → (1, 1, 1).
- `espacio`: `29` y `F0 29` → (1, 1, 2).
- `mantener`:
  - `E0 6B` tres veces y `E0 F0 6B` → (2, 1, 2);
  - otra vez `E0 6B` y `E0 F0 6B` → (3, 1, 2).
- `otra_tecla`: `1C`, `F0 1C`, `6B` (sin `E0`) y `F0 6B` → (3, 1, 2).
- `paridad_mal`:
  - `5A` con la paridad mal → (3, 1, 2);
  - `5A` bien y `F0 5A` → (3, 1, 3).
- `timeout`:
  - 4 bits de una trama y `2 * TIMEOUT_CICLOS` ciclos en reposo;
  - después, `5A` y `F0 5A` → (3, 1, 4).

- [x] **Paso 2: escribir `src/teclado.vhd`**

**Entrada:**
- Hay un `SYNCHRNZR` (componente) para `PS2_CLK` y otro para `PS2_DATA`.
- El flanco de bajada de `PS2_CLK` se detecta con el valor sincronizado y su valor del ciclo anterior.

**Receptor:**
- Usa un registro de desplazamiento de 11 bits y un contador de bits.
- **Timeout:** hay un contador de ciclos que vuelve a 0 en cada flanco de bajada. Si hay una
  trama a medias y llega a `TIMEOUT_CICLOS`, el contador de bits vuelve a 0.
- **Al llegar el bit 11:**
  - se comprueba que el inicio es `'0'`, la parada `'1'` y la paridad impar;
  - si está bien, sale el byte con un pulso `byte_listo` de un ciclo;
  - la paridad se calcula con una función con un bucle, porque VHDL-93 no tiene el `xor` de un vector.

**Decodificador:**
- Registros:
  - `extendido`: ha llegado un `E0`;
  - `soltando`: ha llegado un `F0`;
  - `izq_pulsada`, `der_pulsada` e `ini_pulsada`.
- Con cada byte que no es `E0` ni `F0`:
  - se mira qué tecla es y se ponen `extendido` y `soltando` a 0;
  - al pulsar, sale el pulso solo si la tecla no estaba ya pulsada;
  - al soltar, se borra su `*_pulsada`.
- Teclas:
  - IZQ es `6B` con `extendido`, y DER es `74` con `extendido`;
  - INI es `5A` o `29`, con o sin `E0`: así también vale el Enter del teclado numérico.

**Salidas:** `K_IZQ`, `K_DER` y `K_INI` salen de registros.

- [x] **Paso 3: ejecutarlo**

Ejecuta: `bash sim/run.sh teclado`
Resultado esperado: `TECLADO: todas las pruebas OK`.

- [x] **Paso 4: commit**

```bash
git add src/teclado.vhd sim/teclado_tb.vhd sim/run.sh
git commit -m "Añade el teclado con su testbench"
git push -u origin mejora-teclado
```

---

### Tarea 4: el teclado en el TOP

**Rama:** `mejora-teclado`

**Ficheros:**
- Modificar: `src/top.vhd`
- Modificar: `sim/top_tb.vhd`
- Modificar: `constraints/top.xdc`
- Modificar: `sim/run.sh`. Añade `teclado` a las dependencias de `top`, después de `entradas`.

**Interfaces:**
- Consume: `TECLADO` de la tarea 3.
- Produce:
  - los puertos `PS2_CLK` y `PS2_DATA : in std_logic` en `TOP`;
  - las señales `p_izq_total`, `p_der_total` y `p_ini_total` (la tarea 8 les añade el acelerómetro).

- [x] **Paso 1: cambiar `top_tb`**

**Señales:** `ps2_clk` y `ps2_data`, inicializadas a `'1'` (las líneas en reposo).

**Generador:** `enviar_byte` copiado de `teclado_tb`, solo con la paridad bien.

Casos:
- `mover_teclado` (nuevo, justo después de `mover`):
  - se manda solo `E0 74`, para que pasen pocos pasos de la carretera;
  - `LED` sigue en `"111"`, así que no ha habido choque;
  - con `AN = "11101111"`, `DP = '0'`: el coche ha vuelto al carril 3 con →;
  - después se manda `E0 F0 74`.
- `reiniciar`: la segunda pulsación de BTNC se cambia por Enter (`5A` y `F0 5A`). Después,
  `esperar_led("011", 100_000, ...)` como antes.

- [x] **Paso 2: cambiar `src/top.vhd`**

- **Puertos:** `PS2_CLK` y `PS2_DATA`.
- **Componente `TECLADO`:** con `generic (TIMEOUT_CICLOS : positive := 200_000)` en la
  declaración. En la instancia no se mapea.
- **Mandos:**
  - `p_izq_total <= p_izq or k_izq;`
  - `p_der_total <= p_der or k_der;`
  - `p_ini_total <= p_ini or k_ini;`
- **Conexiones:** `COCHE` recibe `p_izq_total` y `p_der_total`, y `FSM_JUEGO` recibe `p_ini_total`.

- [x] **Paso 3: pines en `top.xdc`**

```
## Teclado USB (el PIC de la placa lo convierte a PS/2)
set_property -dict { PACKAGE_PIN F4  IOSTANDARD LVCMOS33 PULLUP true } [get_ports { PS2_CLK }];  # PS2_CLK
set_property -dict { PACKAGE_PIN B2  IOSTANDARD LVCMOS33 PULLUP true } [get_ports { PS2_DATA }]; # PS2_DATA
```

El `PULLUP` no molesta con el teclado puesto. Sin teclado, evita que las líneas se queden al aire
y den pulsos falsos.

- [x] **Paso 4: comprobar que elabora** con el método del principio del plan. Añade
  `../../src/teclado.vhd` después de `entradas.vhd`.
  Resultado esperado: sin errores.

- [x] **Paso 5: commit**

```bash
git add src/top.vhd sim/top_tb.vhd constraints/top.xdc sim/run.sh
git commit -m "Conecta el teclado en el top"
git push
```

> **Cambios después de la revisión (16-12-2026):**
> - **Filtro en `TECLADO`:** `PS2_CLK` pasa por un filtro de 20 ciclos (`docs/problemas.md`,
>   problema 4). `teclado_tb` tiene el caso nuevo `pico`.
> - **Bits más largos en los testbenches:** `MEDIO_BIT` pasa a 40 en los dos testbenches, y
>   `TIMEOUT` a 200 en `teclado_tb`.
> - **`top_tb`:** después de `mover_teclado` hay un BTNL, para que el choque sea en el carril 2.
>   La flecha se suelta después de la pausa.

- [ ] **Paso 6: probarlo de verdad.** Este paso espera a que `mejora-vidas` esté en `main`.
  1. Ejecuta `git checkout mejora-teclado && git merge main` y después `bash sim/run.sh top`.
     Resultado esperado: `TOP: todas las pruebas OK`.
  2. Haz `git push`.

- [ ] **Paso 7: Vivado y placa.** Teclado con cable y sin hub, en el conector USB HOST. Apunta el
  resultado de cada punto:
  - ← y → mueven el coche un carril.
  - Una flecha mantenida mueve un solo carril.
  - Enter y espacio hacen lo mismo que BTNC.
  - Los botones siguen funcionando.
  - Sin teclado, el juego va igual que antes.

- [ ] **Paso 8: fusionar**

```bash
git checkout main && git pull && git merge mejora-teclado && git push
```

---

### Tarea 5: integrar la velocidad creciente (Iker)

Esta tarea empieza cuando Iker haya subido a `mejora-velocidad` su `TEMPORIZADOR` con el
testbench en verde, y `mejora-vidas` esté en `main`.

**Ficheros:**
- Modificar: `src/top.vhd`

**Interfaces:**
- Consume: `TEMPORIZADOR` de ampliaciones 4.2.

- [ ] **Paso 1:** `git fetch && git checkout mejora-velocidad && git merge main`
- [ ] **Paso 2: cambiar `src/top.vhd`**
  - El componente `TEMPORIZADOR` lleva los genéricos `PASOS_ACELERAR := 10`,
    `DECREMENTO_MS := 25` y `PERIODO_MIN_MS := 100`. En la instancia no se mapean.
  - Se conecta `REINICIAR => reiniciar`, y no `reiniciar_pista`: la reaparición no frena el juego.
- [ ] **Paso 3:** `bash sim/run.sh top` → `TOP: todas las pruebas OK`. El `top_tb` no cambia:
  con la velocidad creciente se choca antes, no después.
- [ ] **Paso 4: commit**: `git add src/top.vhd && git commit -m "Conecta la velocidad creciente en el top" && git push`
- [ ] **Paso 5: placa.** Apunta el resultado de cada punto:
  - La carretera va cada vez más rápida.
  - Después de la pausa sigue igual de rápida.
  - La partida nueva vuelve a la velocidad de SW1–SW0.
- [ ] **Paso 6: fusionar**: `git checkout main && git pull && git merge mejora-velocidad && git push`

---

### Tarea 6: integrar el récord y los LED RGB (Iker)

Esta tarea empieza cuando Iker haya subido a `mejora-record` `MARCADOR`, `PANTALLA` y `LED_RGB`,
con sus testbenches en verde.

**Ficheros:**
- Modificar: `src/top.vhd`
- Modificar: `sim/top_tb.vhd`
- Modificar: `constraints/top.xdc`
- Modificar: `sim/run.sh`. Añade `led_rgb` a las dependencias de `top`.

**Interfaces:**
- Consume: `MARCADOR` (4.3, con `TERMINAR`, `MEJOR` y `BATIDO`), `PANTALLA` (con `MEJOR`) y `LED_RGB` (4.4).
- Produce: los puertos `RGB16` y `RGB17 : out std_logic_vector(2 downto 0)` en `TOP`.

- [ ] **Paso 1:** `git fetch && git checkout mejora-record && git merge main`
- [ ] **Paso 2: cambiar `top_tb`**
  - **Señales:** `rgb16` y `rgb17`.
  - **`verde`** (justo después de llegar a `LED = "000"` en la primera partida):
    - se dejan pasar 5 ciclos, porque `BATIDO` llega uno o dos ciclos después que `MODO_PUNTOS`
      y puede verse un ciclo de rojo que en la placa no se nota;
    - en los 300 ciclos siguientes, `RGB16` y `RGB17` valen `"010"` algún ciclo, y el bit 2
      (rojo) no se pone nunca a `'1'`;
    - la primera partida siempre bate el récord, porque tiene al menos 1 punto.
  - **`mejor`:** se guarda `SEG` con `AN = "11111110"` (unidades de `PUNTOS`). Con `AN = "11101111"`
    (unidades de `MEJOR`), `SEG` tiene que ser igual.
  - **`reiniciar`:** después del BTNC que lleva a ESPERA, `RGB16` y `RGB17` valen `"000"` durante 300 ciclos.
- [ ] **Paso 3: cambiar `src/top.vhd`**
  - **Puertos:** `RGB16` y `RGB17`.
  - **`MARCADOR`:** `TERMINAR => modo_puntos`, `MEJOR => mejor` y `BATIDO => batido`.
  - **`PANTALLA`:** `MEJOR => mejor`.
  - **`LED_RGB`:** con `generic (BRILLO : natural := 32)`, que no se mapea. Se conecta
    `MOSTRAR => modo_puntos`, `BATIDO => batido`, `RGB16 => RGB16` y `RGB17 => RGB17`.
- [ ] **Paso 4: pines en `top.xdc`**, bajo `## LED RGB LD16 y LD17: verde si se bate el record, rojo si no`:

| Puerto | Pin | Comentario |
|---|---|---|
| `RGB16[2]` | N15 | `# LED16_R` |
| `RGB16[1]` | M16 | `# LED16_G` |
| `RGB16[0]` | R12 | `# LED16_B` |
| `RGB17[2]` | N16 | `# LED17_R` |
| `RGB17[1]` | R11 | `# LED17_G` |
| `RGB17[0]` | G14 | `# LED17_B` |

- [ ] **Paso 5:** `bash sim/run.sh top` → `TOP: todas las pruebas OK`. Después, el commit:

```bash
git add src/top.vhd sim/top_tb.vhd constraints/top.xdc sim/run.sh
git commit -m "Conecta el récord y los LED RGB en el top"
git push
```

- [ ] **Paso 6: placa.** Apunta el resultado de cada punto:
  - Primera partida: verde.
  - Una partida peor: rojo.
  - Igualar el récord: rojo.
  - En FIN, el récord a la izquierda y los puntos a la derecha.
  - CPU_RESET no borra el récord.
  - El brillo no deslumbra.

  Si los colores salen al revés o siempre encendidos, el problema es la polaridad de `LED_RGB`:
  se avisa a Iker.
- [ ] **Paso 7: fusionar**: `git checkout main && git pull && git merge mejora-record && git push`

---

### Tarea 7: integrar la dificultad (Paula e Iker)

Esta tarea empieza cuando estén en `mejora-dificultad` `CARRETERA` y `COCHE` (de Paula) y
`PANTALLA` (de Iker), con `ANCHO` como puerto y sus testbenches en verde.

**Ficheros:**
- Modificar: `src/top.vhd`
- Modificar: `sim/top_tb.vhd`
- Modificar: `constraints/top.xdc`

**Interfaces:**
- Consume: `CARRETERA`, `COCHE` y `PANTALLA` con `ANCHO : in std_logic_vector(2 downto 0)` (4.5).
- Produce: `SW : in std_logic_vector(3 downto 0)` en `TOP`, y la señal `sw_sync(3 downto 0)`.

- [ ] **Paso 1:** `git fetch && git checkout mejora-dificultad && git merge main`
- [ ] **Paso 2: cambiar `top_tb`.** `SW` pasa a 4 bits y se usa `sw <= "0011"` (ancho 3 y
  velocidad máxima). Todo lo demás tiene que seguir pasando igual.
- [ ] **Paso 3: cambiar `src/top.vhd`**
  - **Interruptores:**
    - `SW : in std_logic_vector(3 downto 0)`;
    - `sincr_sw` pasa a `for i in 0 to 3`;
    - `VELOCIDAD => sw_sync(1 downto 0)`.
  - **Ancho:**
    - se quita la constante `ANCHO`;
    - `CARRETERA`, `COCHE` y `PANTALLA` se quedan sin genérico y reciben `ANCHO => ancho`.
  - **Registro `ancho`:**
    - `ancho : std_logic_vector(2 downto 0) := "011"`, con reset asíncrono a `"011"`;
    - se carga solo con `reiniciar = '1'`, con esta tabla:

| `sw_sync(3 downto 2)` | `ancho` |
|---|---|
| `"00"` | `"011"` (3) |
| `"01"` | `"100"` (4) |
| `"10"` y `"11"` | `"010"` (2) |

- [ ] **Paso 4: pines en `top.xdc`**, bajo `## Interruptores SW3-SW2: ancho de la carretera`:
  `SW[2]` en M13 y `SW[3]` en R15.
- [ ] **Paso 5:** `bash sim/run.sh top` → `TOP: todas las pruebas OK`. Después, el commit:

```bash
git add src/top.vhd sim/top_tb.vhd constraints/top.xdc
git commit -m "Conecta la dificultad en el top"
git push
```

- [ ] **Paso 6: placa.** Apunta el resultado de cada punto:
  - Cada posición de SW3–SW2 da su ancho.
  - Con 2 y con 4 carriles se choca en los bordes.
  - Mover SW3–SW2 en mitad de la partida no cambia nada hasta la siguiente.
- [ ] **Paso 7: fusionar**: `git checkout main && git pull && git merge mejora-dificultad && git push`

---

### Tarea 8: integrar el acelerómetro (Paula)

Esta tarea empieza cuando Paula haya subido a `mejora-acelerometro` el `ACELEROMETRO` con su testbench en verde.

**Ficheros:**
- Modificar: `src/top.vhd`
- Modificar: `sim/top_tb.vhd`
- Modificar: `constraints/top.xdc`
- Modificar: `sim/run.sh`. Añade `acelerometro` a las dependencias de `top`.

**Interfaces:**
- Consume: `ACELEROMETRO` (4.7).
- Produce: los puertos `SW15`, `ACL_MISO`, `ACL_MOSI`, `ACL_SCLK` y `ACL_CSN` en `TOP`.

- [ ] **Paso 1:** `git fetch && git checkout mejora-acelerometro && git merge main`
- [ ] **Paso 2: cambiar `top_tb`.**
  - Entradas: `sw15 <= '0'` y `acl_miso <= '0'`.
  - Hay que añadir las señales de las tres salidas `ACL_*`.
  - Todo lo demás tiene que seguir pasando igual.
- [ ] **Paso 3: cambiar `src/top.vhd`**
  - **Puertos:**
    - entradas: `SW15` y `ACL_MISO`;
    - salidas: `ACL_MOSI`, `ACL_SCLK` y `ACL_CSN`.
  - **Interruptores:**
    - `sw_todos <= SW15 & SW;` (5 bits);
    - `sincr_sw` pasa a `for i in 0 to 4` sobre `sw_todos`;
    - `EN => sw_sync(4)`.
  - **Componente `ACELEROMETRO`:** con los genéricos y sus valores de 4.7. En la instancia no se mapean.
  - **Mandos:**
    - `p_izq_total <= p_izq or k_izq or a_izq;`
    - `p_der_total <= p_der or k_der or a_der;`
- [ ] **Paso 4: pines en `top.xdc`:**
  - `SW15` en V10, con su comentario `# SW15: activa el acelerometro`;
  - bajo `## Acelerometro ADXL362 (SPI)`: `ACL_MISO` en E15, `ACL_MOSI` en F14, `ACL_SCLK` en F15 y `ACL_CSN` en D15.
- [ ] **Paso 5:** `bash sim/run.sh top` → `TOP: todas las pruebas OK`. Después, el commit:

```bash
git add src/top.vhd sim/top_tb.vhd constraints/top.xdc sim/run.sh
git commit -m "Conecta el acelerómetro en el top"
git push
```

- [ ] **Paso 6: placa.** Apunta el resultado de cada punto:
  - Con SW15 abajo, inclinar no hace nada.
  - Con SW15 arriba:
    - inclinar mueve el coche hacia ese lado, un carril cada 0,2 s;
    - en horizontal no se mueve.

  Si el eje o el signo están al revés, se avisa a Paula.
- [ ] **Paso 7: fusionar**: `git checkout main && git pull && git merge mejora-acelerometro && git push`

---

### Tarea 9: las mejoras en la memoria

Se hace en `main`. `memoria/main.tex` solo se edita aquí: se compila en Overleaf.

**Ficheros:**
- Modificar: `memoria/main.tex`

- [ ] **Paso 1: requisitos y decisiones** (se puede hacer ya)
  - En REQUISITOS, la viñeta «Se valoran niveles de dificultad…» pasa a hablar de las seis
    mejoras: las tres de la propuesta y las tres que sugirió el tutor.
  - En «Decisiones de diseño», la viñeta de los LEDs explica que en la versión final muestran las vidas.
- [ ] **Paso 2: sección MEJORAS** (se puede hacer ya)
  - **Introducción:** las sugerencias del tutor y una tabla de las 6 mejoras (mejora, quién,
    módulos y estado).
  - **Una subsección por mejora.** Las de Erick van completas:
    - **Vidas, pausa y reaparición:**
      - el diagrama de estados en TikZ con los 4 estados, con el mismo estilo que `fig:fsm`;
      - la tabla de salidas de 4.1;
      - `reiniciar_pista` en el `TOP`, y por qué `MARCADOR` y `TEMPORIZADOR` no la reciben;
      - los casos de `fsm_juego_tb`.
    - **Teclado:**
      - la trama de 11 bits;
      - la tabla de códigos (`E0 6B`, `E0 74`, `5A`, `29` y `F0`);
      - cómo se evita la repetición, y el timeout;
      - los casos de `teclado_tb`.
  - **Las otras cuatro:** lo que dice `docs/ampliaciones.md`, más un `\pendiente{}` para los
    detalles y el resultado en la placa que pasen Iker y Paula.
- [ ] **Paso 3: VERIFICACIÓN** (se puede hacer ya)
  - En la tabla de Erick, las filas de `fsm_juego_tb` (la nueva) y de `teclado_tb`, con el tiempo que da nvc.
  - En `top_tb`, las comprobaciones nuevas.
- [ ] **Paso 4: comprobar que los entornos cuadran**

```bash
diff <(grep -o '\\begin{[a-zA-Z*]*}' memoria/main.tex | sed 's/begin/X/' | sort) \
     <(grep -o '\\end{[a-zA-Z*]*}' memoria/main.tex | sed 's/end/X/' | sort)
```

Resultado esperado: no sale nada.

- [ ] **Paso 5: commit**

```bash
git add memoria/main.tex
git commit -m "Añado las mejoras a la memoria"
git pull --rebase && git push
```

- [ ] **Paso 6: al final**, conforme se fusionen las mejoras:
  - se cambia su estado en la tabla;
  - se añaden sus problemas resueltos;
  - se copia el `top.xdc` final en el anexo.
