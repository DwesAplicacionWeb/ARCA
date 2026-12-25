import '../models/document_item.dart';

/// Nivel de prioridad visual de una tarjeta táctica de primeros auxilios.
enum MedicalCardPriority {
  critical('CRÍTICO'),
  urgent('URGENTE'),
  environmental('AMBIENTAL'),
  protocol('PROTOCOLO');

  const MedicalCardPriority(this.label);
  final String label;
}

/// Ficha estructurada de consulta rápida en campo (uso personal offline).
class MedicalQuickCard {
  const MedicalQuickCard({
    required this.filename,
    required this.title,
    required this.priority,
    required this.summary,
    required this.warningSigns,
    required this.steps,
    required this.doNot,
    required this.fieldNotes,
    required this.sourceRef,
  });

  final String filename;
  final String title;
  final MedicalCardPriority priority;
  final String summary;
  final List<String> warningSigns;
  final List<String> steps;
  final List<String> doNot;
  final List<String> fieldNotes;
  final String sourceRef;
}

/// Prefijo interno de ruta para identificar fichas médicas estructuradas.
const String kMedicalCardPathPrefix = 'card://';

/// Categoría usada al indexar las tarjetas en SQLite FTS5.
const String kMedicalQuickCardsCategory = DocumentCategories.firstAid;

/// Busca la tarjeta estructurada a partir del `filePath` almacenado en SQLite.
MedicalQuickCard? findMedicalCardByFilePath(String filePath) {
  if (!filePath.startsWith(kMedicalCardPathPrefix)) return null;
  final filename = filePath.substring(kMedicalCardPathPrefix.length);
  for (final card in kMedicalQuickCards) {
    if (card.filename == filename) return card;
  }
  return null;
}

/// Tarjetas de referencia rápida basadas en principios de soporte vital
/// prehospitalario en trauma (PHTLS 10.ª ed.) adaptadas a uso personal en campo.
///
/// Se omiten deliberadamente técnicas hospitalarias invasivas (intubación,
/// cricotiroidotomía, descompresión con aguja o vías intraóseas).
const List<MedicalQuickCard> kMedicalQuickCards = <MedicalQuickCard>[
  MedicalQuickCard(
    filename: 'tarjeta_phtls_01_xabcde.txt',
    title: 'Evaluación primaria XABCDE',
    priority: MedicalCardPriority.critical,
    summary:
        'Secuencia rápida para identificar y tratar primero lo que mata antes.',
    warningSigns: <String>[
      'Sangrado arterial pulsátil o charco de sangre en expansión.',
      'Inconsciencia, gorgoteo, estridor o ausencia de respiración.',
      'Piel pálida, fría, sudorosa, confusión o agitación inexplicable.',
    ],
    steps: <String>[
      '0. Seguridad de la escena: comprueba peligros (tráfico, fuego, electricidad, derrumbes) y usa guantes si dispones de ellos.',
      'X — Hemorragia exanguinante: detén de inmediato cualquier sangrado externo masivo (presión directa, torniquete o empaquetamiento) antes de pasar a la vía aérea.',
      'A — Vía aérea y control cervical: comprueba si habla con normalidad. Si está inconsciente o con trauma, abre la vía aérea con tracción mandibular manteniendo cabeza y cuello alineados.',
      'B — Respiración (Ventilación): mira, escucha y siente el tórax. Frecuencia normal en adulto: 10–20 rpm. Busca heridas abiertas en el pecho o dificultad respiratoria grave.',
      'C — Circulación y shock: controla sangrados menores, palpa pulso radial y revisa color/temperatura de la piel. Coloca en decúbito supino si hay signos de shock.',
      'D — Déficit neurológico: evalúa nivel de conciencia con AVDI (Alerta, responde a Voz, responde a Dolor, Inconsciente), pupilas y movilidad de extremidades.',
      'E — Exposición y entorno: expón solo lo necesario para detectar lesiones ocultas y cubre de inmediato para evitar la hipotermia.',
    ],
    doNot: <String>[
      'No te acerques si la escena no es segura para ti.',
      'No retrases el control de una hemorragia masiva por revisar otras lesiones menores.',
      'No dejes al herido destapado sobre suelo frío o húmedo.',
    ],
    fieldNotes: <String>[
      'Reevalúa XABCDE cada pocos minutos o siempre que cambie el estado del herido.',
      'Un paciente traumatizado confuso o combativo debe considerarse con falta de oxígeno (hipoxia) o lesión cerebral hasta demostrar lo contrario.',
    ],
    sourceRef: 'Referencia de estudio personal: PHTLS 10.ª ed. (Cap. 6).',
  ),
  MedicalQuickCard(
    filename: 'tarjeta_phtls_02_hemorragias.txt',
    title: 'Hemorragia grave: torniquete y empaquetamiento',
    priority: MedicalCardPriority.critical,
    summary:
        'Control inmediato de hemorragias potencialmente mortales en extremidades o zonas de unión.',
    warningSigns: <String>[
      'Sangre roja brillante a chorro o flujo continuo abundante.',
      'Ropa empapada rápidamente o amputación parcial/total.',
      'Mareo, palidez marcada o pérdida progresiva de conciencia.',
    ],
    steps: <String>[
      '1. Tumba al herido boca arriba (riesgo de desmayo rápido por pérdida de sangre) y expón la herida.',
      '2. Aplica presión directa firme sobre el punto de sangrado con gasa o paño limpio.',
      '3. En extremidad con sangrado grave incontrolable, coloca un torniquete comercial homologado (tipo CAT) 5–7 cm por encima de la herida o "alto y apretado" sobre el miembro si el foco no está claro.',
      '4. Ajusta la cinta bien tensa antes de girar el molinete; gira hasta que el sangrado se detenga por completo y desaparezca el pulso distal.',
      '5. Bloquea el molinete, asegura la correa y anota la hora exacta de colocación en la cinta o en la frente del herido.',
      '6. Si el sangrado persiste tras apretar al máximo, coloca un segundo torniquete inmediatamente adyacente por encima del primero.',
      '7. En zonas donde no cabe torniquete (ingles, axilas, cuello lateral): localiza el foco sangrante, empaqueta la cavidad firmemente con gasa hemostática (o gasa simple) y mantén presión directa continua al menos 3 minutos con hemostático o 10 minutos con gasa simple.',
      '8. Tras controlar el sangrado por empaquetamiento, fija con vendaje compresivo firme (tipo vendaje israelí) sin retirar las gasas internas.',
    ],
    doNot: <String>[
      'Nunca coloques un torniquete sobre una articulación (rodilla o codo) ni sobre bolsillos con objetos.',
      'No aflojes ni retires el torniquete una vez puesto salvo indicación médica cualificada.',
      'No retires las gasas empapadas del interior de una herida empaquetada: añade presión o más gasa encima si es necesario.',
    ],
    fieldNotes: <String>[
      'Un torniquete bien colocado duele mucho; el dolor no es motivo para aflojarlo.',
      'Anotar la hora exacta de aplicación es clave para el equipo sanitario que reciba al herido.',
    ],
    sourceRef: 'Referencia de estudio personal: PHTLS 10.ª ed. (Cap. 3).',
  ),
  MedicalQuickCard(
    filename: 'tarjeta_phtls_03_via_aerea.txt',
    title: 'Vía aérea básica y posición segura',
    priority: MedicalCardPriority.critical,
    summary:
        'Mantener permeable la respiración con maniobras manuales seguras sin equipo invasivo.',
    warningSigns: <String>[
      'Ronquidos, gorgoteo, estridor o incapacidad para hablar o toser.',
      'Cianosis (labios o dedos azulados) o esfuerzo respiratorio extremo.',
      'Frecuencia respiratoria muy lenta (< 10 rpm) o muy rápida (> 30 rpm).',
    ],
    steps: <String>[
      '1. Si el paciente habla con voz clara, la vía aérea está permeable en ese momento.',
      '2. En paciente inconsciente con sospecha de trauma: usa tracción mandibular (coloca los dedos tras el ángulo de la mandíbula y empújala hacia delante sin extender el cuello).',
      '3. Si no hay sospecha de trauma cervical, puedes realizar la maniobra frente-mentón.',
      '4. Revisa la boca visualmente y retira solo cuerpos extraños o sangre claramente visibles.',
      '5. Si hay vómito o sangrado oral en paciente con posible lesión espinal, gíralo en bloque (logroll) manteniendo cabeza, cuello y tronco alineados para drenar.',
      '6. Si el paciente está inconsciente, respira con normalidad y NO hay sospecha de lesión de columna, colócalo en posición lateral de seguridad y vigila su respiración continuamente.',
    ],
    doNot: <String>[
      'No realices barridos a ciegas con los dedos dentro de la boca (puedes empujar el objeto más profundo).',
      'No hiperextiendas el cuello si hubo caída, accidente de tráfico o golpe en cabeza/espalda.',
      'No dejes solo a un herido inconsciente boca arriba sin vigilar la vía aérea.',
    ],
    fieldNotes: <String>[
      'La causa más frecuente de obstrucción en una persona inconsciente boca arriba es la caída de la propia lengua hacia atrás.',
    ],
    sourceRef: 'Referencia de estudio personal: PHTLS 10.ª ed. (Cap. 7).',
  ),
  MedicalQuickCard(
    filename: 'tarjeta_phtls_04_trauma_toracico.txt',
    title: 'Trauma torácico y heridas de pecho',
    priority: MedicalCardPriority.critical,
    summary:
        'Actuación inicial ante heridas penetrantes o golpes fuertes en el tórax.',
    warningSigns: <String>[
      'Herida en el pecho que succiona aire o hace burbujas de sangre ("herida soplante").',
      'Dolor torácico intenso, dificultad respiratoria creciente o respiración asimétrica.',
      'Coloración azulada, agitación extrema o venas del cuello muy marcadas.',
    ],
    steps: <String>[
      '1. Expón el tórax por delante y por detrás para buscar orificios de entrada y salida.',
      '2. Ante una herida torácica abierta/soplante, séllala inmediatamente con un parche torácico oclusivo ventilado (con válvula) o, si no hay, un plástico limpio sellado por 3 lados dejando el borde inferior libre como válvula.',
      '3. Si el herido está consciente y sin sospecha de lesión espinal, permítele adoptar una posición semisentada que le facilite respirar (o recostado sobre el lado lesionado si tolera mejor).',
      '4. Si empeora bruscamente la dificultad respiratoria tras poner un parche oclusivo sellado, levanta brevemente un borde para dejar salir aire atrapado ("burp" / purgado) y vuelve a apoyar.',
      '5. Reevalúa la respiración y el nivel de conciencia de forma continua y abriga al paciente.',
    ],
    doNot: <String>[
      'Nunca retires un objeto empalado en el tórax; inmovilízalo alrededor con gasas.',
      'No cierres los 4 lados de un plástico improvisado sin vigilar un empeoramiento respiratorio súbito.',
      'No realices punciones torácicas sin formación médica avanzada y material específico.',
    ],
    fieldNotes: <String>[
      'Revisa siempre la espalda y las axilas: una herida penetrante posterior puede pasar inadvertida.',
    ],
    sourceRef: 'Referencia de estudio personal: PHTLS 10.ª ed. (Cap. 10).',
  ),
  MedicalQuickCard(
    filename: 'tarjeta_phtls_05_shock.txt',
    title: 'Shock e hipoperfusión',
    priority: MedicalCardPriority.critical,
    summary:
        'Detección temprana y estabilización básica cuando falta riego sanguíneo a los órganos vitales.',
    warningSigns: <String>[
      'Tempranos: ansiedad, inquietud, pulso rápido, piel pálida, fría y sudorosa, sed intensa.',
      'Tardíos (muy grave): confusión, somnolencia, pulso radial muy débil o ausente, respiración rápida y superficial.',
    ],
    steps: <String>[
      '1. Controla cualquier hemorragia externa de inmediato (la causa más común en trauma es la pérdida de sangre).',
      '2. Mantén al herido tumbado boca arriba (decúbito supino) y evita esfuerzos o que se ponga de pie.',
      '3. Prevén la hipotermia de forma agresiva: aísla del suelo frío, retira ropa mojada y cubre con manta térmica o ropa seca (incluso en días templados).',
      '4. Inmoviliza fracturas importantes para reducir el dolor y el sangrado interno.',
      '5. Vigila respiración, pulso y estado mental cada 5 minutos y anota los cambios con la hora.',
    ],
    doNot: <String>[
      'No esperes a que baje la tensión arterial o pierda el conocimiento para actuar: esos son signos tardíos.',
      'No des comida ni bebida si está somnoliento, confuso, con náuseas o con sospecha de lesión abdominal o necesidad de cirugía.',
      'No dejes al paciente tendido directamente sobre pavimento, tierra fría o humedad.',
    ],
    fieldNotes: <String>[
      'En trauma, la hipotermia empeora gravemente la coagulación de la sangre (tríada letal junto con acidosis y coagulopatía). Abrigar salva vidas.',
    ],
    sourceRef: 'Referencia de estudio personal: PHTLS 10.ª ed. (Cap. 3).',
  ),
  MedicalQuickCard(
    filename: 'tarjeta_phtls_06_tce_columna.txt',
    title: 'Trauma craneoencefálico y columna vertebral',
    priority: MedicalCardPriority.urgent,
    summary:
        'Protección cerebral y restricción del movimiento espinal ante golpes fuertes o caídas.',
    warningSigns: <String>[
      'Pérdida de conciencia (aunque sea breve), confusión, somnolencia progresiva o vómitos repetidos.',
      'Pupilas desiguales, convulsiones, salida de líquido claro/sangre por oído o nariz.',
      'Dolor en cuello o espalda, hormigueo, pérdida de fuerza o sensibilidad en brazos o piernas.',
    ],
    steps: <String>[
      '1. Ante mecanismo de riesgo (caída de altura, accidente de tráfico, golpe directo en cabeza/cuello), pide al herido que no mueva la cabeza.',
      '2. Estabiliza manualmente cabeza y cuello en posición neutra alineada (mirando al frente) salvo que encuentre resistencia, dolor agudo o espasmo muscular al alinear.',
      '3. Prioriza siempre la vía aérea y la respiración: la falta de oxígeno agrava de inmediato cualquier lesión cerebral.',
      '4. Si hay sospecha de TCE sin lesión espinal, mantener la cabeza ligeramente elevada (~30°) puede ayudar; si hay sospecha espinal, mantén todo el cuerpo alineado.',
      '5. Registra periódicamente AVDI, respuesta pupilar y cualquier cambio en el habla o la fuerza de las extremidades.',
    ],
    doNot: <String>[
      'No fuerces el cuello a posición recta si hay dolor intenso o bloqueo mecánico: inmovilízalo en la posición hallada.',
      'No quites el casco a un motorista salvo que impida gestionar la vía aérea o respiración y sepas retirarlo entre dos personas estabilizando el cuello.',
      'No subestimes un golpe en la cabeza en personas mayores o que tomen anticoagulantes aunque parezcan estar bien al inicio.',
    ],
    fieldNotes: <String>[
      'Si el herido consciente y colaborador puede salir con seguridad sin dolor cervical ni déficits neurológicos, evitar maniobras bruscas innecesarias reduce complicaciones.',
    ],
    sourceRef: 'Referencia de estudio personal: PHTLS 10.ª ed. (Caps. 8 y 9).',
  ),
  MedicalQuickCard(
    filename: 'tarjeta_phtls_07_abdomen_pelvis.txt',
    title: 'Trauma abdominal, pélvico y objetos empalados',
    priority: MedicalCardPriority.urgent,
    summary:
        'Manejo seguro de lesiones internas graves con alto riesgo de hemorragia oculta.',
    warningSigns: <String>[
      'Abdomen duro ("en tabla"), muy doloroso, distendido o con hematomas.',
      'Salida de órganos por una herida (evisceración) o presencia de un objeto clavado.',
      'Dolor intenso en caderas/pelvis o inestabilidad pélvica tras caída o atropello.',
    ],
    steps: <String>[
      '1. Evisceración (órganos expuestos): cubre suavemente los órganos con gasas estériles humedecidas con suero salino o agua limpia, y encima un vendaje seco sin apretar.',
      '2. Objeto empalado: deja el objeto en su sitio y rodéalo con gasas gruesas y vendaje para impedir que se mueva durante el traslado.',
      '3. Sospecha de fractura pélvica: minimiza cualquier movimiento; si dispones de faja pélvica (o sábana ancha bien colocada), aplícala a la altura de los trocánteres mayores (caderas, no cintura) y junta suavemente los pies/rodillas.',
      '4. Vigila signos de shock interno y protege contra la hipotermia.',
    ],
    doNot: <String>[
      'Nunca intentes reintroducir órganos salidos hacia el interior del abdomen.',
      'Nunca extraigas un objeto empalado (salvo si atraviesa la mejilla y bloquea directamente la vía aérea).',
      'No presiones ni "pruebes" repetidamente si la pelvis cruje o se mueve: puede desatar una hemorragia interna mortal.',
    ],
    fieldNotes: <String>[
      'Las fracturas de pelvis y lesiones de bazo o hígado pueden acumular litros de sangre sin sangrado visible al exterior.',
    ],
    sourceRef: 'Referencia de estudio personal: PHTLS 10.ª ed. (Caps. 11 y 12).',
  ),
  MedicalQuickCard(
    filename: 'tarjeta_phtls_08_fracturas.txt',
    title: 'Fracturas, luxaciones y ferulización',
    priority: MedicalCardPriority.urgent,
    summary:
        'Inmovilización segura de extremidades para reducir dolor, daño vascular y sangrado.',
    warningSigns: <String>[
      'Deformidad evidente, hinchazón rápida, crepitación o incapacidad de mover el miembro.',
      'Hueso visible atravesando la piel (fractura abierta).',
      'Extremidad pálida, fría, entumecida o sin pulso por debajo de la lesión (urgencia vascular).',
    ],
    steps: <String>[
      '1. Controla primero cualquier hemorragia; en fractura abierta, cubre el hueso y la herida con apósito estéril sin intentar empujar el hueso hacia dentro.',
      '2. Evalúa el estado neurovascular distal (PSM: Pulso, Sensibilidad y Movimiento en los dedos) ANTES de inmovilizar.',
      '3. Retira anillos, relojes o pulseras del miembro lesionado antes de que se inflame.',
      '4. Acolcha bien la férula improvisada o comercial e inmoviliza incluyendo la articulación superior y la inferior a la fractura (en luxaciones, inmoviliza en la posición encontrada).',
      '5. Vuelve a comprobar PSM (pulso, sensibilidad y movimiento) DESPUÉS de fijar la férula. Si el pulso desaparece, afloja el vendaje de inmediato.',
      '6. Aplica frío local envuelto en tela (nunca hielo directo) durante periodos de 15–20 min para limitar la inflamación.',
    ],
    doNot: <String>[
      'No intentes "colocar" o reducir luxaciones ni fracturas deformadas si la extremidad tiene pulso y color normales.',
      'No ates la férula directamente sobre el foco de fractura ni demasiado apretada.',
      'No descuides signos de dolor desproporcionado y tensión extrema en la extremidad (posible síndrome compartimental).',
    ],
    fieldNotes: <String>[
      'Una fractura de fémur cerrada puede provocar una pérdida interna importante de sangre: vigila signos de shock.',
    ],
    sourceRef: 'Referencia de estudio personal: PHTLS 10.ª ed. (Cap. 12).',
  ),
  MedicalQuickCard(
    filename: 'tarjeta_phtls_09_quemaduras.txt',
    title: 'Quemaduras térmicas, químicas y eléctricas',
    priority: MedicalCardPriority.urgent,
    summary:
        'Detener el daño tisular, estimar gravedad y evitar infección e hipotermia.',
    warningSigns: <String>[
      'Quemaduras en cara, cuello, hollín en nariz/boca, pelos nasales chamuscados o voz ronca (sospecha de lesión por inhalación).',
      'Quemaduras circunferenciales (que rodean pecho o extremidad), manos, pies, genitales o grandes superficies (> 10–20 %).',
      'Quemadura eléctrica (puede causar lesiones internas y arritmias aunque la marca externa sea pequeña).',
    ],
    steps: <String>[
      '1. Detén el proceso de quemadura de forma segura (en fuego: detenerse, tirarse y rodar; en electricidad: corta la corriente antes de tocar a la víctima).',
      '2. Retira ropa que NO esté pegada a la piel, así como anillos, relojes y cinturones antes de que aparezca el edema.',
      '3. En quemaduras térmicas pequeñas o moderadas recientes, enfría con agua limpia fresca/templada durante 10–20 minutos para aliviar el dolor y frenar el daño.',
      '4. En quemaduras químicas: cepilla primero si es polvo seco y luego irriga abundantemente con agua limpia durante al menos 20 minutos protegiéndote a ti mismo.',
      '5. Cubre la zona con apósito estéril limpio, seco y antiadherente (o film transparente limpio sin apretar en extremidades) y abriga al paciente para evitar hipotermia.',
      '6. Estima la extensión con la Regla de los 9 en adultos (cabeza 9 %, cada brazo 9 %, tronco anterior 18 %, espalda 18 %, cada pierna 18 %, periné 1 %) o usando la palma y dedos del paciente ≈ 1 %.',
    ],
    doNot: <String>[
      'Nunca apliques hielo, agua helada, pasta de dientes, aceite, mantequilla ni remedios caseros.',
      'No arranques ropa adherida a la herida ni rompas ampollas intactas.',
      'No enfríes durante mucho tiempo quemaduras muy extensas: provoca hipotermia grave.',
    ],
    fieldNotes: <String>[
      'Ante cualquier sospecha de inhalación de humo en incendio cerrado, la inflamación de la vía aérea puede cerrarla progresivamente en minutos u horas.',
    ],
    sourceRef: 'Referencia de estudio personal: PHTLS 10.ª ed. (Cap. 13).',
  ),
  MedicalQuickCard(
    filename: 'tarjeta_phtls_10_ambiental.txt',
    title: 'Hipotermia, congelación y golpe de calor',
    priority: MedicalCardPriority.environmental,
    summary:
        'Actuación en emergencias térmicas por frío o calor extremo sin soporte hospitalario.',
    warningSigns: <String>[
      'Hipotermia leve (35–32 °C): escalofríos intensos, torpeza, habla arrastrada.',
      'Hipotermia moderada/grave (< 32 °C): cesan los escalofríos, confusión, letargo, rigidez, respiración y pulso muy lentos.',
      'Golpe de calor: piel muy caliente (> 40 °C), confusión, delirio, convulsiones o colapso (urgencia vital inmediata).',
    ],
    steps: <String>[
      'Hipotermia — 1. Protege del viento y la lluvia, retira ropa mojada cortándola para evitar movimientos bruscos y aísla del suelo.',
      'Hipotermia — 2. Envuelve en capas secas (saco de dormir, mantas, gorro y capa cortaviento) y aplica calor suave en tronco/axilas/ingles (nunca directo sobre la piel para no quemar).',
      'Hipotermia — 3. Si está plenamente consciente y traga bien, ofrece bebidas tibias azucaradas. En hipotermia moderada/grave, moviliza con extrema suavidad en horizontal (riesgo de arritmia cardíaca).',
      'Congelación — Retira anillos/botas mojadas y protege la zona con gasas secas entre los dedos. Solo recalienta en agua tibia (37–39 °C) si tienes certeza absoluta de que NO volverá a congelarse.',
      'Golpe de calor — Lleva a la sombra, retira exceso de ropa y enfría activamente de inmediato (inmersión en agua fresca si es posible, o mojar abundantemente la piel + abanicar + compresas frías en cuello, axilas e ingles).',
    ],
    doNot: <String>[
      'No frotes ni masajees extremidades congeladas ni personas con hipotermia.',
      'No des alcohol ni bebidas con cafeína ante frío o calor extremo.',
      'No recalientes un miembro congelado con fuego directo ni si habrá que caminar después bajo cero (la recongelación causa daño mucho peor).',
    ],
    fieldNotes: <String>[
      'En agua fría (< 20 °C), permanecer quieto conservando el calor aumenta más la supervivencia que intentar nadar largas distancias.',
    ],
    sourceRef: 'Referencia de estudio personal: PHTLS 10.ª ed. (Cap. 19).',
  ),
  MedicalQuickCard(
    filename: 'tarjeta_phtls_11_sample_remoto.txt',
    title: 'Evaluación secundaria SAMPLE y entorno remoto',
    priority: MedicalCardPriority.protocol,
    summary:
        'Recogida ordenada de datos y cuidados prolongados cuando no hay evacuación inmediata.',
    warningSigns: <String>[
      'Empeoramiento progresivo del nivel de conciencia, respiración o coloración.',
      'Signos de infección en heridas tras horas/días (enrojecimiento creciente, calor, pus, fiebre).',
      'Deshidratación progresiva (orina muy oscura o escasa, sequedad marcada, mareo).',
    ],
    steps: <String>[
      '1. Solo tras estabilizar XABCDE, realiza la entrevista SAMPLE y anótala con la hora:',
      '   · S — Síntomas y signos (dónde duele, qué nota).',
      '   · A — Alergias conocidas.',
      '   · M — Medicación habitual (especialmente anticoagulantes, insulina o cardiopatías).',
      '   · P — Patologías / antecedentes médicos relevantes.',
      '   · L — Última ingesta (comida o bebida y hora).',
      '   · E — Eventos previos al accidente o incidente.',
      '2. Exploración de cabeza a pies: busca hematomas, deformidades, heridas o zonas dolorosas ocultas.',
      '3. En entorno remoto / aislamiento prolongado: limpia heridas menores con abundante agua potable a presión suave, cubre con apósito limpio y revisa diariamente.',
      '4. Controla refugio, aislamiento térmico, hidratación oral (solo si está despierto, orientado y sin trauma abdominal) y registra signos vitales cada 30–60 minutos.',
    ],
    doNot: <String>[
      'No retrasar intervenciones vitales del XABCDE por completar la entrevista SAMPLE.',
      'No cierres heridas sucias o profundas con pegamento o suturas improvisadas en campo.',
      'No descuides la higiene básica, la eliminación ni la prevención de úlceras por presión en esperas largas.',
    ],
    fieldNotes: <String>[
      'Anotar en papel o en la pestaña Notas de ARCA las horas exactas (torniquete, signos vitales, cambios) es de enorme ayuda cuando llegue asistencia.',
    ],
    sourceRef: 'Referencia de estudio personal: PHTLS 10.ª ed. (Caps. 6 y 21).',
  ),
];
