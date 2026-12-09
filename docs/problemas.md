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
