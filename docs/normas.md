# Normas del grupo

| Persona | Plan | Ficheros que le tocan |
|---|---|---|
| Erick Mollinedo Lara | `docs/plan_erick.md` | bloques de las prácticas, `entradas`, `fsm_juego`, `top`, `constraints/` |
| Iker Muñoz Arriero | `docs/plan_iker.md` | `temporizador`, `marcador`, `pantalla` |
| Paula Verdejo Rodríguez | `docs/plan_paula.md` | `lfsr`, `carretera`, `coche` |

## El contrato

- `docs/diseno.md` fija las entidades, los puertos y el comportamiento de cada módulo.
  **Nadie cambia un puerto ni un genérico** sin hablarlo antes con el grupo y cambiarlo
  primero en el diseño.
- Cada uno toca **solo sus ficheros**: `src/<modulo>.vhd` y `sim/<modulo>_tb.vhd`. Si un fallo
  está en el módulo de otro, se le avisa y lo arregla esa persona.

## Git

- Se hace un commit por tarea del plan, con un mensaje corto en castellano.
- Todos trabajamos en `main`. Antes de subir: `git pull --rebase` y después `git push`.
- Cada uno sube sus commits con su propia identidad (`git config user.name` / `user.email`).

## VHDL

- Se sigue el estilo de las prácticas: `IEEE.STD_LOGIC_1164` + `IEEE.NUMERIC_STD`, componentes
  con `component` + `port map` y máquinas de estados de 3 procesos como en la P3.
- Los comentarios van en castellano y **sin tildes** dentro de los `.vhd`.
- Todo tiene que compilar en **VHDL-93**, que es lo que usa Vivado por defecto. Nada de VHDL-2008:
  ni leer un puerto `out`, ni `to_string`, ni `process(all)`.
- Cada módulo tiene su testbench en `sim/<modulo>_tb.vhd`, con:
  - `assert ... severity failure`;
  - un `report "<MODULO>: todas las pruebas OK"` al final;
  - el reloj parado con la señal `fin` (plantilla en `docs/diseno.md`, sección 5).

## Probar

- Con nvc (`brew install nvc`): `bash sim/run.sh <modulo>`. La prueba es buena si termina con
  `<MODULO>: todas las pruebas OK` y sin ningún `assert` fallado.
- Sin nvc: en EDA Playground, como explica `docs/diseno.md` en la sección 5.
- Una tarea no está terminada hasta que su testbench pasa.
