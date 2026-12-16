# Problemas resueltos

Cada vez que encontramos y resolvemos un problema, lo apuntamos aquí: qué pasaba,
cómo lo vimos, cómo lo arreglamos y cómo comprobamos el arreglo. Sirve para el
apartado «Problemas resueltos» de la memoria y de la presentación.

Los problemas que evitamos ya desde el diseño (por ejemplo, un LFSR que arrancara a
cero) están explicados en `docs/diseno.md`, sección 7.

Para añadir uno, copia la plantilla del final.

---

## 1. El detector de flanco daba el pulso al soltar el botón

- **Módulo y autor:** `EDGEDTCTR` (Erick) · 2026-12-08
- **Qué pasaba:** el `EDGEDTCTR` de la práctica 2 busca el patrón `"100"` en las tres
  últimas muestras de la entrada. Eso es un flanco de bajada: el pulso sale **al soltar**
  el botón. En el juego, el coche se movería al levantar el dedo, y con una pulsación
  larga parecería que reacciona tarde.
- **Cómo se detectó:** con el testbench nuevo `sim/edgedtctr_tb.vhd`. Su caso `pulsar`
  sube la entrada y la deja 10 ciclos a `'1'`, y espera que `EDGE` valga `'1'`
  exactamente un ciclo. Con la versión de la práctica 2, falla:
  ```
  ** Failure: 150ns+0: pulsar: EDGE no vale 1 exactamente un ciclo al pulsar.
  ```
- **Solución:** cambiar el patrón a `"011"`: la muestra más antigua a `'0'` y las dos
  más recientes a `'1'`, es decir, el botón se acaba de pulsar. Además, `sreg` tiene
  ahora valor inicial `"000"`.
- **Comprobación:** `bash sim/run.sh edgedtctr` →
  `EDGEDTCTR: todas las pruebas OK`. El caso `soltar` comprueba además que al soltar ya
  no sale ningún pulso.

## 2. Los testbenches de las prácticas terminaban con un fallo

- **Módulo y autor:** todos los testbenches (Erick) · 2026-12-08
- **Qué pasaba:** en las prácticas, el reloj del testbench no se paraba nunca, así que
  la simulación se terminaba a la fuerza con
  `assert false report "Simulacion finalizada. Test superado." severity failure;`.
  El simulador lo trata como un fallo y devuelve el código de salida 1, igual que
  cuando una prueba falla de verdad. Así no se distingue a simple vista (ni desde
  `sim/run.sh`) si el testbench ha pasado.
- **Cómo se detectó:** al ejecutar con nvc el `debouncer_tb` original de la práctica 3:
  ```
  ** Failure: 310ns+0: Simulacion finalizada. Test superado.
  ```
  (código de salida 1, aunque todas las pruebas habían pasado).
- **Solución:** una señal `fin` que para el reloj
  (`clk <= not clk after CLK_PERIOD / 2 when not fin else '0';`). Cuando el proceso de
  estímulos acaba, pone `fin <= true`, y la simulación termina sola porque ya no
  quedan eventos. El final es un `report "<MODULO>: todas las pruebas OK" severity note;`.
  La plantilla está en `docs/diseno.md`, sección 5.
- **Comprobación:** el mismo testbench con el final nuevo da
  `** Note: 310ns+0: DEBOUNCER: todas las pruebas OK` y código de salida 0.

## 3. La prueba de la reaparición de `top_tb` no podía fallar

- **Módulo y autor:** `top_tb`, mejora de las vidas (Erick) · 2026-12-16
- **Qué pasaba:** el caso `reaparecer` miraba, durante la pausa, si el coche estaba en el
  carril 3. Pero el coche ya estaba en el carril 3 cuando chocaba, y la carretera no se
  miraba. La prueba pasaba aunque la reaparición no funcionara.
- **Cómo se detectó:** al revisar la rama con modelos sencillos de los módulos de la
  base (escritos a partir de `docs/diseno.md`, fuera del repo), porque los de verdad aún
  no estaban. Con `reiniciar_pista <= reiniciar;` (sin `REAPARECER`), `top_tb` seguía
  dando `TOP: todas las pruebas OK`.
- **Solución:**
  - un BTNL antes del choque, para que el coche choque en el carril 2;
  - en la pausa se mira también la carretera: el dígito del carril 5 tiene que tener el
    borde en las tres filas (`SEG = "0110110"`), es decir, la carretera está recta.
- **Comprobación:**
  - con el `TOP` bueno: `TOP: todas las pruebas OK`;
  - sin `REAPARECER`: `** Failure: 20820ns+0: reaparecer: durante la pausa el coche no vuelve al carril 3.`

## 4. Un pico en PS2_CLK desalineaba las tramas del teclado

- **Módulo y autor:** `TECLADO` (Erick) · 2026-12-16
- **Qué pasaba:** el receptor tomaba los flancos de bajada de `PS2_CLK` directamente del
  sincronizador. Un pico de ruido de pocos nanosegundos contaba como un bit más, y todas
  las tramas siguientes llegaban desplazadas hasta que pasaba el timeout. Se perdían
  pulsaciones, o incluso salía un byte falso que pasaba la paridad.
- **Cómo se detectó:** en la revisión de la rama. El ejemplo de teclado de Digilent
  filtra las líneas PS/2, y un caso nuevo de `teclado_tb` (`pico`: un pico de 2 ciclos
  entre `E0` y `74`) lo confirma. Sin filtro, falla:
  ```
  ** Failure: 445420ns+0: pico: un pico en PS2_CLK desalinea las tramas. Pulsos (izq, der, ini) = (3, 1, 4).
  ```
- **Solución:** un filtro en `PS2_CLK`: un nivel nuevo solo se acepta si dura 20 ciclos
  seguidos (200 ns), y el flanco de bajada sale del filtro. Un bit PS/2 dura 60–100 µs,
  así que el filtro no molesta.
- **Comprobación:** `bash sim/run.sh teclado` → `TECLADO: todas las pruebas OK`.

---

## Plantilla

```markdown
## N. Título corto del problema

- **Módulo y autor:** `MODULO` (nombre) · fecha
- **Qué pasaba:**
- **Cómo se detectó:** testbench, caso y la salida del simulador
- **Solución:**
- **Comprobación:** comando y resultado
```
