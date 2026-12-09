# Carretera Coche

Trabajo final de VHDL de **Sistemas Electrónicos Digitales** (ETSIDI, curso 2026-27), Grupo 05:
Erick Mollinedo Lara, Paula Verdejo Rodríguez e Iker Muñoz Arriero.

Juego para la **Nexys 4 DDR**: el coche (el punto decimal) tiene que seguir una carretera
que baja por los displays de 7 segmentos y gira a izquierda y derecha. BTNL y BTNR mueven
el coche, BTNC empieza la partida, SW1–SW0 eligen la velocidad y CPU_RESET reinicia.

- Diseño y contrato entre módulos: [`docs/diseno.md`](docs/diseno.md)
- Normas del grupo: [`docs/normas.md`](docs/normas.md)
- Plan de cada integrante: [`docs/plan_erick.md`](docs/plan_erick.md), [`docs/plan_iker.md`](docs/plan_iker.md), [`docs/plan_paula.md`](docs/plan_paula.md)
- Problemas resueltos durante el trabajo: [`docs/problemas.md`](docs/problemas.md)

## Estructura

```
src/          un fichero .vhd por entidad
sim/          testbenches (<modulo>_tb.vhd) y run.sh
constraints/  top.xdc para la Nexys 4 DDR
docs/         diseño y planes
```

## Simular un módulo

```bash
brew install nvc          # una sola vez
bash sim/run.sh carretera # compila en VHDL-93 y ejecuta sim/carretera_tb.vhd
```
