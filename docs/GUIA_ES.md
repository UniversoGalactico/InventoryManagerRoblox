# Guía rápida de InventoryManagerRoblox

[English](../README.md) · [API completa](API.md)

## Para qué sirve

Gestiona mochilas con objetos acumulables, crafting e intercambios. Si una operación no puede completarse, no modifica ninguna cantidad. No es un sistema de DataStore, economía, UI ni equipamiento.

## Instalación

1. Crea un ModuleScript llamado `InventoryManagerRoblox` en ServerScriptService.
2. Pega [el módulo](../InventoryManagerRoblox.lua).
3. Crea otro Script de servidor y prueba:

```lua
local Inventario = require(game.ServerScriptService.InventoryManagerRoblox)
local catalogo = {madera = 10, espada = 1}
local mochila = assert(Inventario.new(catalogo, 3))

assert(mochila:add("madera", 20))
assert(mochila:apply({remove = {madera = 10}, add = {espada = 1}}))
print(mochila:count("espada")) -- 1
print(mochila:getSpace()) -- 1 espacio libre, 3 totales
```

Cada entrada del catálogo define cuánto cabe en un stack. Once unidades de madera con un límite de 10 ocupan dos espacios. Los objetos del mismo ID son idénticos, aunque no se puedan apilar.

## Funciones principales

| Quiero... | Uso |
| --- | --- |
| Agregar/quitar objetos | `mochila:add(id, cantidad)` / `mochila:remove(id, cantidad)` |
| Crear un objeto con materiales | `mochila:apply({remove=..., add=...})` |
| Comprobar si cabe una operación | `mochila:canApply(...)` |
| Transferir un objeto | `Inventario.transfer(a, b, id, cantidad)` |
| Intercambiar varios tipos | `Inventario.exchange(a, b, {give=..., take=...})` |
| Ampliar capacidad | `mochila:resize(10)` |
| Leer objetos para guardar | `mochila:getItems()` |
| Leer estado para la interfaz | `mochila:getSnapshot()` |

Usa `compileCatalog` una sola vez y reutiliza el catálogo en muchos jugadores. Si un intercambio necesita confirmación, conserva la revisión de las dos mochilas al acordar la oferta. Una revisión obsoleta provoca rechazo; no sustituye comprobar identidad, permisos y consentimiento.

**Importante:** mantén el inventario en el servidor. Nunca aceptes recetas, precios ni ofertas arbitrarias del cliente. Las transacciones son atómicas en un mismo contexto serial de Luau, no entre servidores ni con DataStore.

## Prueba automática

Importa [el modelo .rbxmx](../examples/InventoryManager_Studio_Test.rbxmx) en ServerScriptService y pulsa F5. El resultado final esperado es `[InventoryManager][FINAL] PASS | 12 directed + 5000 model operations + 3 Roblox checks`.

No necesitas activar servicios en línea ni preparar assets. La prueba realiza también una serialización JSON local, sin escribir datos persistentes. Para consultar las validaciones y limitaciones, mira [Testing](TESTING.md) y [Audit](../AUDIT.md).
