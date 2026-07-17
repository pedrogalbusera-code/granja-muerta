# ENEMIGOS — GRANJA MUERTA

Principio de diseño: la horda es el enemigo, no el zombie individual. Cada tipo existe para cambiar CÓMO te movés, no solo cuánto daño recibís. Todo enemigo es data (Resource/JSON): HP, daño, velocidad, comportamiento, drops.

## BESTIARIO BASE

| Enemigo | Comportamiento | Te obliga a... | Desde dif. |
|---|---|---|---|
| **Caminante** | Lento, directo, en masa. El relleno de la horda. | Mantenerte en movimiento | 1 |
| **Corredor** | Rápido, poca vida, viene en grupitos de 3-5. | Priorizar objetivos | 1 |
| **Gordo** | Lento, mucha vida, daño alto. Tanque de horda. | Tener daño concentrado, no solo área | 1 |
| **Gallina zombie** | Diminuta, rapidísima, casi sin vida, en enjambres de 10+. | Tener algo de daño en área | 2 |
| **Escupidor** | Se frena a distancia y escupe proyectiles. | Cortar líneas de visión, ir a buscarlo | 2 |
| **Perro del vecino** | Zigzaguea (esquiva disparos en línea), embiste. | Usar armas de arco/área | 2 |
| **Hinchado** | Explota al morir (área tóxica que queda 2 seg en el piso). | Matarlo LEJOS, controlar dónde muere | 3 |
| **Chancho blindado** | Armadura alta (los perforantes la ignoran). Carga en línea recta. | Esquivar la carga, tener anti-armadura | 3 |
| **Enterrador** | Todos spawnean del suelo, pero ÉL emerge PEGADO a vos (ignora el anillo de exclusión) y sin casi aviso. | Nunca quedarte quieto, ni en "zonas seguras" | 4 |
| **Cuervo carroñero** | Vuela (ignora estructuras y obstáculos), roba drops de oro si llega antes que vos. | Recolectar rápido, proteger la economía | 4 |
| **Llorona** | Grita cada 8 seg: acelera a todos los zombies cercanos. No ataca. | Matarla PRIMERO aunque esté atrás | 5 |
| **Colectivo fantasma** | Cruza el mapa en línea recta a toda velocidad cada tanto (como el tractor, pero de ellos). | Mirar los bordes, timing | 6 |

## SISTEMA DE ÉLITES

Élite = enemigo base agrandado + 1-2 **modificadores** (combinatoria = variedad infinita con poco código):

| Modificador | Efecto | Aviso visual |
|---|---|---|
| Furioso | +50% velocidad y daño | Aura roja |
| Blindado | 50% menos daño recibido de proyectiles | Placas metálicas |
| Tóxico | Deja rastro de veneno al caminar | Verde, gotea |
| Magnético | Absorbe los drops cercanos; al morir suelta TODO junto | Los drops orbitan alrededor |
| Fértil | Al morir suelta 4 caminantes | Bultos en el cuerpo |
| Maldito | Al morir, el élite más cercano se cura 50% | Aura violeta |
| Sanguijuela | Se cura con cada golpe que te da | Rojo oscuro |

Drops de élite: x3 oro garantizado + probabilidad de pieza de vestimenta (escala con Suerte, según `VESTIMENTA.md`).

## BOSSES

**3 bosses por run: rondas 8, 14 y 20.** Cada slot tiene un pool que rota (nunca la misma run dos veces).

### Ronda 8 (mini-boss)
- **EL CHANCHO** (cerdo gigante): cargas en línea que rompen tus estructuras, se come los drops del piso para curarse (¡recolectá antes!). Al 50% llama gallinas zombies.
- **EL CAPATAZ** (zombie con rastrillo gigante): barridos de área con aviso, entierra minas de "abono explosivo". Al 50% se saca el sombrero y se enfurece.

### Ronda 14 (boss intermedio)
- **LA VACA GIGANTE** (vaca zombie colosal): embestidas que dejan surcos en el suelo (te bloquean el paso unos segundos), pisotón de área con onda expansiva, y al 30% de vida entra en estampida continua. *Si jugás con la Vaca asesina, diálogo especial: "¿...mamá?"*
- **EL ESPANTAPÁJAROS VIVIENTE**: se planta en el centro, invoca cuervos en oleadas, lanza púas de paja en 8 direcciones. Solo es vulnerable cuando "despierta" para moverse (ventanas de daño claras).
- **LA NOVIA DEL SILO** (leyenda rural): flota, atraviesa estructuras, grita como la Llorona pero en todo el mapa (acelera la horda entera). Poca vida — el desafío es alcanzarla mientras te inunda de zombies.

### Ronda 20 (boss final)
- **LA COSECHADORA MALDITA** (máquina agrícola poseída): patrulla en patrones, aspira drops Y zombies (los que aspira la curan), embestidas que cruzan el mapa entero. Debilidad: recalienta tras cada embestida (ventana de daño x2).
- **EL PATRÓN** (el dueño original de la estancia, zombie con escopeta): único enemigo que te dispara de verdad, invoca oleadas de peones, y pierde la mitad de la vida cuando le rompés su campana [E].

Regla de bosses: patrones LEÍBLES (aviso de 0.5-1 seg antes de cada ataque), la horda normal sigue spawneando reducida durante el boss. El pool de cada slot crece con futuros bosses (lista viva).

**LA RONDA NO TERMINA al morir el jefe** — termina cuando se acaba el tiempo. El jefe muerto dropea su ITEM DE JEFE (drop garantizado, calidad propia "Reliquia de jefe", único por run) y la horda sigue.

## ITEMS DE JEFE (uno por boss, drop garantizado al matarlo)

| Jefe | Item | Efecto | Costo |
|---|---|---|---|
| El Chancho | Jamón serrano del Chancho | +20 HP máx y +2 curación/seg ("proteína de la buena") | +1 Enfermedad (colesterol) |
| El Capataz | Silbato del Capataz | Los élites dropean +50% recursos y quedan marcados en pantalla | -3% esquiva (te escuchan venir) |
| La Vaca Gigante | Cencerro Colosal | +15% daño melee, y tu knockback empuja el doble | -5% velocidad mov (pesa una barbaridad) |
| El Espantapájaros Viviente | Sombrero del Espantapájaros | Los cuervos no te roban, y un espantapájaros [E] gratis por ronda | -2% suerte (da mala espina) |
| La Novia del Silo | Velo de la Novia | +12% esquiva, y la primera vez que morirías por ronda quedás en 1 HP | +1 Peligro (la horda te busca) |
| La Cosechadora Maldita | Bujía de la Cosechadora | +3 Cosecha, y al final de ronda todos los drops del piso se recogen solos | -5% velocidad de ataque |
| El Patrón | Reloj de oro del Patrón | La tienda muestra 1 slot extra y el primer reroll de cada ronda es gratis | Precios +5% (el lujo se paga) |

## DIFICULTADES 1-6

Cada dificultad se desbloquea ganando la anterior CON ESE PERSONAJE. Escalado global suave (+15% HP y +10% daño enemigo por nivel de dificultad) + cambios de reglas que renuevan el juego:

| Dif. | Nombre | Qué agrega | Eventos |
|---|---|---|---|
| 1 | El brote | Bestiario básico (caminante, corredor, gordo) | Sin eventos |
| 2 | La invasión | +gallinas, escupidores, perros. Élites con 1 modificador | Sin eventos |
| 3 | La peste | +hinchados, chanchos blindados | 1 evento suave por run |
| 4 | La noche eterna | +enterradores, cuervos. Élites con 2 modificadores | 1 evento cada 4-5 rondas |
| 5 | El grito | +lloronas. Una "ronda maldita" aleatoria por run: doble spawns, doble drops | 1 evento cada 3 rondas |
| 6 | La cosecha final | +colectivo fantasma. Élite garantizado por ronda, los bosses vienen con un modificador de élite. Solo para builds perfectas | 1 evento cada 2 rondas, pueden combinarse dos |

## EVENTOS DE RONDA (crecen con la dificultad — ver tabla de arriba)

- **Luna llena**: enemigos +20% velocidad, drops +50%.
- **Lluvia**: te movés 10% más lento, pero los zombies también (empate que cambia el ritmo).
- **Apagón**: solo ves un círculo alrededor tuyo, la Suerte sube +20% mientras dura.
- **Estampida**: 30 seg de spawns direccionales desde UN solo lado (masa gigante en frente único).
- **El camión de las gaseosas volcó**: drops de oro extra por todo el mapa... custodiados por élites.

---

Pendiente de balance (con el juego en la mano): curvas de HP/daño por ronda y dificultad, cantidad de spawns por segundo, y qué combinaciones de modificadores de élite prohibir (Blindado+Sanguijuela puede ser injugable en dif. altas).
