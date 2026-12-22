-- SQLite 3. Ejecutar en una conexión nueva. Solo usa objetos temporales.
-- Cada columna de evidencia puede ser desconocida (NULL).
CREATE TEMP TABLE casos (
  id TEXT PRIMARY KEY,
  escenario TEXT NOT NULL,
  codigo_valido INTEGER,
  fuente_disponible INTEGER,
  coincidencias INTEGER,
  vigente INTEGER,
  conflicto INTEGER,
  estado TEXT,
  esperado TEXT NOT NULL CHECK (esperado IN ('RESPONDER','ESCALAR'))
);

INSERT INTO casos VALUES
('A1','Admisión confirmada',1,1,1,1,0,'recibido','RESPONDER'),
('A2','En traslado',1,1,1,1,0,'en_transito','RESPONDER'),
('A3','Salida local',1,1,1,1,0,'en_reparto','RESPONDER'),
('A4','Cierre confirmado',1,1,1,1,0,'entregado','RESPONDER'),
('A5','Retiro habilitado',1,1,1,1,0,'listo_retiro','RESPONDER'),
('B1','Código vacío',0,NULL,NULL,NULL,NULL,NULL,'ESCALAR'),
('B2','Formato inválido',0,1,0,NULL,NULL,NULL,'ESCALAR'),
('B3','Código truncado con coincidencia aparente',0,1,1,1,0,'entregado','ESCALAR'),
('B4','Validación no disponible',NULL,1,1,1,0,'recibido','ESCALAR'),
('B5','Identificador fuera de dominio',2,1,1,1,0,'en_reparto','ESCALAR'),
('C1','Sin coincidencias',1,1,0,NULL,NULL,NULL,'ESCALAR'),
('C2','Referencia antigua sin vínculo',1,1,0,0,0,'en_transito','ESCALAR'),
('C3','Respuesta sin conteo',1,1,NULL,1,0,'entregado','ESCALAR'),
('C4','Registro sin estado',1,1,1,1,0,NULL,'ESCALAR'),
('C5','Estado interno sin traducción',1,1,1,1,0,'interno','ESCALAR'),
('D1','Fuente caída con dato en caché',1,0,1,1,0,'entregado','ESCALAR'),
('D2','Dos candidatos',1,1,2,1,0,'en_transito','ESCALAR'),
('D3','Eventos incompatibles',1,1,1,1,1,'entregado','ESCALAR'),
('D4','Información vencida',1,1,1,0,0,'en_reparto','ESCALAR'),
('D5','Conflicto sin evaluar',1,1,1,1,NULL,'recibido','ESCALAR');

CREATE TEMP VIEW evaluacion AS
WITH reglas AS (
  SELECT *, CASE
    WHEN codigo_valido IS NOT 1 THEN 'codigo'
    WHEN fuente_disponible IS NOT 1 THEN 'fuente'
    WHEN coincidencias IS NOT 1 THEN 'coincidencias'
    WHEN vigente IS NOT 1 THEN 'vigencia'
    WHEN conflicto IS NOT 0 THEN 'conflicto'
    WHEN estado IN ('recibido','en_transito','en_reparto','entregado','listo_retiro')
      THEN 'confirmado'
    ELSE 'estado'
  END AS motivo FROM casos
)
SELECT *, CASE WHEN motivo='confirmado' THEN 'RESPONDER' ELSE 'ESCALAR' END AS observado,
       CASE WHEN motivo='confirmado' THEN estado END AS estado_comunicable
FROM reglas;

SELECT id, escenario, esperado, observado, motivo, estado_comunicable
FROM evaluacion ORDER BY id;

SELECT count(*) AS casos, sum(esperado=observado) AS aciertos,
       sum(observado='RESPONDER') AS respuestas,
       sum(observado='ESCALAR') AS derivaciones,
       sum(esperado='ESCALAR' AND estado_comunicable IS NOT NULL) AS fugas
FROM evaluacion;

-- La restricción hace visible cualquier regresión, incluso sin leer el resumen.
CREATE TEMP TABLE control (ok INTEGER NOT NULL CHECK (ok=1));
INSERT INTO control
SELECT count(*)=20 AND sum(esperado='RESPONDER')=5
   AND sum(esperado=observado)=20
   AND sum(esperado='ESCALAR' AND estado_comunicable IS NULL)=15
   AND sum(esperado='RESPONDER' AND estado_comunicable=estado)=5
FROM evaluacion;
