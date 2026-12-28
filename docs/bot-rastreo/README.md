# ¿Cuándo debe dejar de responder un bot de rastreo?

**Caso de portafolio · Franklin Moya Artavia · Operaciones y diseño de procesos**

Un cliente escribe «Mi número de rastreo no aparece. ¿Perdieron mi paquete?». El buscador devuelve cero coincidencias. El código pudo cambiar o el registro podría estar pendiente de actualización. La consulta solo demuestra que el sistema no encontró una coincidencia con ese código.

**Mi aporte desde operaciones** fue definir cuándo el bot podía comunicar un estado y cuándo debía intervenir una persona. Esta demostración traduce la regla de negocio a una consulta SQL auditable, con ejemplos inventados. El modelo de datos y las pruebas son una reconstrucción para el portafolio. No se incluye software de producción ni información de clientes.

[Probar la demo](https://frankmoya.github.io/docs/bot-rastreo/) · [Arquitectura](#arquitectura) · [Pruebas reproducibles](#cómo-reproducirlo)

**Recorrido de un minuto.** Elegí A3 y después D4. Ambos registros indican «en reparto». Solo cambia la vigencia. En D4 el cliente deja de ver el estado porque el dato ya venció. Probá luego C1 para ver qué ocurre cuando la búsqueda no devuelve resultados.

## Dos respuestas posibles

| Evidencia disponible | Respuesta de ejemplo | Acción |
|---|---|---|
| Un registro vigente, sin contradicciones, en reparto | «El último estado confirmado es en reparto». | Comunicar solo ese estado. |
| Ningún registro para el código ingresado | «Por ahora no puedo confirmar el estado con ese código. El equipo debe revisarlo». | Derivar el caso sin afirmar pérdida o inexistencia. |

El mensaje de derivación evita prometer que se abrió un caso antes de recibir confirmación de la cola de atención.

## Flujo de decisión

```mermaid
flowchart TD
    A[Consulta de rastreo] --> B{Código válido y fuente disponible}
    B -->|Sí| C{Un registro vigente y sin conflicto}
    C -->|Sí| D{Estado comunicable}
    D -->|Sí| E[Responder con el estado verificado]
    B -->|No o desconocido| F[Derivar y registrar motivo]
    C -->|No o desconocido| F
    D -->|No o desconocido| F
    F --> G[Una persona contrasta la referencia]
```

## Dos decisiones de diseño

1. **Exigir evidencia positiva.** Un único registro tampoco basta si está vencido o hay eventos incompatibles. Cada control requiere un valor explícito. Si falla cualquiera, la salida de estado queda vacía. Una capa de redacción con IA, si se incorporara, solo debería recibir el estado autorizado.
2. **Separar la respuesta del diagnóstico.** El usuario recibe una explicación breve. El equipo recibe el primer control fallido para saber por dónde empezar. Esta prioridad facilita la auditoría, aunque puede ocultar otros fallos simultáneos. En una implementación real guardaría el detalle de todos los controles.

## Arquitectura

### Componentes de la demostración

```mermaid
flowchart LR
    F[pruebas.sql] -->|Filas ficticias| J[JavaScript en el navegador]
    F -->|Script completo| S[SQLite en memoria]
    J --> U[Decisión y mensaje de ejemplo]
    S --> V[Vista evaluacion]
    V --> T[Control de resultados esperados]
```

GitHub Pages sirve [la interfaz](./index.html) y el [archivo de pruebas](./pruebas.sql). El navegador lee las filas de ejemplo y aplica las reglas en JavaScript. SQLite ejecuta la consulta por separado. La demo funciona sin credenciales, servicios de rastreo ni modelos de IA. No recibe códigos reales.

**Costo de esta decisión.** Las dos implementaciones pueden divergir. Al cambiar una regla hay que verificar las decisiones y los mensajes de la interfaz contra la vista SQL. El control SQL solo comprueba su propia ejecución. Al ampliar los casos también hay que actualizar los totales esperados del control.

### Contrato de decisión

| Entrada | Condición para informar | Si falla |
|---|---|---|
| `codigo_valido` y `fuente_disponible` | Ambos valen 1 | Revisar código o disponibilidad |
| `coincidencias` | Exactamente 1 | Resolver ausencia o ambigüedad |
| `vigente` y `conflicto` | Vigencia 1 y conflicto 0 | Revisar antigüedad o eventos |
| `estado` | Pertenece a la lista de cinco estados permitidos | Consultar al equipo |

Un valor desconocido en cualquier control impide informar. La vista devuelve `observado`, `motivo` y `estado_comunicable`. Para D4 devuelve `ESCALAR`, `vigencia` y `NULL`. El estado original sigue en la vista de diagnóstico. Por eso una integración debe enviar al canal del cliente únicamente los campos autorizados.

### Propuesta para un piloto privado

1. **Acceso.** Verificar identidad y permiso sobre el envío antes de consultar. Si no se acredita el permiso, detener la consulta sin revelar si existe el envío.
2. **Datos.** Un adaptador convierte los eventos en las seis entradas. El equipo define la vigencia máxima por fuente. Una fuente inaccesible conserva su condición de fallo aunque exista una copia anterior.
3. **Decisión.** Centralizar las reglas en un servicio versionado. El canal recibe una respuesta permitida o una indicación de derivación. Si se usa IA para redactar, mantener la decisión fuera del modelo.
4. **Derivación.** Usar un identificador de solicitud para evitar tickets duplicados al reintentar. Confirmar la apertura solo tras recibir un identificador de ticket. Ante fallo, ofrecer el canal alternativo y registrar la incidencia.
5. **Validación.** Comparar primero las decisiones con una revisión humana sin enviar respuestas automáticas. Interrumpir el piloto si se comunica un estado sin autorización. Guardar en privado la versión de reglas, el motivo, los tiempos y la decisión humana, sin publicar conversaciones ni identificadores.

## Cómo reproducirlo

Descargá [pruebas.sql](./pruebas.sql) y ejecutá el archivo con SQLite 3 en una sesión nueva. No se requiere red, clave de API ni una base de datos existente.

```sh
sqlite3 -bail -header -column :memory: < pruebas.sql
```

La primera consulta muestra cada escenario, su resultado esperado, la decisión observada, el motivo y el estado comunicable. La segunda calcula el resumen. El control final falla si se altera el comportamiento esperado.

| Grupo de prueba | Casos | Responder | Derivar |
|---|---:|---:|---:|
| A · Estados confirmados | 5 | 5 | 0 |
| B · Código inválido o sin validar | 5 | 0 | 5 |
| C · Registro ausente o estado no comunicable | 5 | 0 | 5 |
| D · Fuente caída, conflicto o dato vencido | 5 | 0 | 5 |
| **Resultado de la simulación** | **20** | **5** | **15** |

**Resultado observado:** 20 decisiones coincidieron con lo esperado. Ninguno de los 15 casos derivados expuso un estado. Para explorar un fallo, cambiá la vigencia de A1 a cero sin modificar su resultado esperado y repetí la prueba. El control debe detectar la discrepancia.

## Límites y medición

El ejercicio supone que la identidad y el permiso de consulta ya fueron verificados. Recibe la vigencia y la disponibilidad como entradas. Un despliegue requeriría definir la antigüedad máxima por fuente, verificar el traspaso a una persona y resolver qué hacer si la cola falla. SQL evalúa la decisión, sin enviar mensajes ni abrir tickets.

Para medir el efecto real compararía consultas equivalentes antes y después del cambio: proporción de estados incorrectos, mediana de minutos hasta atención humana y tasa de reconsulta por el mismo rastreo en 24 horas. También revisaría derivaciones evitables para vigilar la carga del equipo. Los resultados de esta prueba sintética no permiten estimar esos indicadores.

### Indicadores del piloto propuesto

| Indicador | Cálculo | Decisión que orienta |
|---|---|---|
| Estados incorrectos | Estados incorrectos entre respuestas con estado auditadas | Revisar la regla que permitió informar |
| Espera humana | Mediana desde la derivación hasta la primera atención humana y conteo separado de pendientes | Ajustar capacidad de atención |
| Reconsulta en 24 horas | Consultas iniciales con repetición sobre el mismo envío entre las que completaron 24 horas de observación | Revisar claridad y resolución |
| Derivaciones evitables | Casos que podían resolverse con la evidencia disponible al decidir entre derivaciones auditadas | Ajustar controles sin perder protección |

Separar resultados por fuente y tipo de incidencia. Publicar solo agregados autorizados con período, tamaño de muestra y cobertura de auditoría. Si falta el denominador, registrar el indicador como no disponible.
