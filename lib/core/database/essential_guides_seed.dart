import '../models/document_item.dart';

/// Guía esencial de supervivencia, preparación y protección civil incluida en el APK.
class EssentialGuideSeedEntry {
  const EssentialGuideSeedEntry({
    required this.filename,
    required this.title,
    required this.category,
    required this.sections,
  });

  final String filename;
  final String title;
  final String category;
  final List<EssentialGuideSection> sections;
}

class EssentialGuideSection {
  const EssentialGuideSection({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;
}

/// 7 guías tácticas esenciales de referencia inmediata en emergencias y apagones
/// (basadas en recomendaciones generales de autoprotección civil y buenas prácticas).
const List<EssentialGuideSeedEntry> kEssentialGuideSeed =
    <EssentialGuideSeedEntry>[
  EssentialGuideSeedEntry(
    filename: 'esencial_primeros_auxilios.txt',
    title: 'Botiquín doméstico y preparación sanitaria',
    category: DocumentCategories.firstAid,
    sections: <EssentialGuideSection>[
      EssentialGuideSection(
        title: '1. Contenido básico del botiquín',
        body:
            'Mantén un botiquín accesible y revisado cada 6 meses: guantes desechables, '
            'gasas estériles, vendas elásticas y vendaje compresivo, esparadrapo, tijeras de '
            'punta roma, pinzas, suero fisiológico en monodosis, antiséptico (p. ej. clorhexidina), '
            'manta térmica, termómetro, bolsa de frío instantáneo y torniquete comercial si sabes usarlo.',
      ),
      EssentialGuideSection(
        title: '2. Medicación personal y registros',
        body:
            'Incluye al menos 7 días de medicación habitual con receta, analgésicos/antitérmicos '
            'básicos, sales de rehidratación oral y una tarjeta en papel con alergias, patologías, '
            'grupo sanguíneo (si se conoce) y dosis habituales.',
      ),
      EssentialGuideSection(
        title: '3. Acceso rápido a protocolos',
        body:
            'Para hemorragias graves, vía aérea, shock, quemaduras, fracturas o hipotermia, '
            'consulta directamente las 11 tarjetas tácticas rápidas en la sección Medicina y primeros auxilios.',
      ),
    ],
  ),
  EssentialGuideSeedEntry(
    filename: 'esencial_agua_potable.txt',
    title: 'Agua potable: reserva y potabilización',
    category: DocumentCategories.water,
    sections: <EssentialGuideSection>[
      EssentialGuideSection(
        title: '1. Reserva doméstica recomendada',
        body:
            'Calcula un mínimo de 2 litros de agua potable por persona y día solo para beber '
            '(3–4 litros si incluyes cocina e higiene básica). Guarda garrafas cerradas en lugar '
            'fresco, oscuro y sin contacto directo con productos químicos. Renueva cada 6–12 meses.',
      ),
      EssentialGuideSection(
        title: '2. Hervido y filtración física',
        body:
            'Si dudas de la calidad del agua, filtra primero los sedimentos con un paño limpio, '
            'filtro de café o filtro cerámico/membrana. Después llévala a ebullición vigorosa '
            'durante al menos 1 minuto (3 minutos por encima de 2.000 m de altitud) y déjala enfriar tapada.',
      ),
      EssentialGuideSection(
        title: '3. Desinfección química de emergencia',
        body:
            'Si no puedes hervir, usa pastillas potabilizadoras comerciales siguiendo la dosis del '
            'fabricante. Como último recurso ante agua clara sin olor químico: lejía doméstica '
            'alimentaria sin perfume ni aditivos (~3,5–5 % hipoclorito): 2 gotas por litro (4 si está '
            'turbia tras filtrar), mezclar y esperar 30 minutos antes de beber. Si no huele levemente '
            'a cloro, repetir y esperar otros 15 minutos.',
      ),
    ],
  ),
  EssentialGuideSeedEntry(
    filename: 'esencial_orientacion.txt',
    title: 'Orientación básica sin red',
    category: DocumentCategories.orientation,
    sections: <EssentialGuideSection>[
      EssentialGuideSection(
        title: '1. Regla STOP si te desorientas',
        body:
            'STOP: Siéntate, Trata de pensar con calma, Observa el entorno (relieve, caminos, '
            'cobertura, luz restante) y Planifica antes de seguir caminando. Avanzar con pánico '
            'consume energía, agua y empeora la situación.',
      ),
      EssentialGuideSection(
        title: '2. Mapa, brújula y referencias naturales',
        body:
            'Orienta el mapa haciendo coincidir su norte con la aguja roja de la brújula lejos de '
            'objetos metálicos o altavoces. En el hemisferio norte, el sol sale por el este, pasa '
            'aproximadamente por el sur al mediodía solar y se pone por el oeste.',
      ),
      EssentialGuideSection(
        title: '3. GPS offline y ahorro de batería',
        body:
            'En modo avión el chip GPS hardware sigue funcionando sin datos móviles ni A-GPS, aunque '
            'la primera fijación en frío puede tardar 1–2 minutos a cielo abierto. Anota las coordenadas '
            'o guárdalas en Favoritos de Mapas antes de apagar la pantalla para ahorrar batería.',
      ),
    ],
  ),
  EssentialGuideSeedEntry(
    filename: 'esencial_refugios.txt',
    title: 'Refugios, abrigo y aislamiento térmico',
    category: DocumentCategories.shelter,
    sections: <EssentialGuideSection>[
      EssentialGuideSection(
        title: '1. Permanencia segura en vivienda',
        body:
            'Durante un apagón invernal o temporal, concentra a todos en la habitación más pequeña '
            'y orientada al sur. Cierra puertas de estancias sin usar, baja persianas, sella rendijas '
            'bajo puertas con toallas y evita que el calor se escape por la estructura del edificio.',
      ),
      EssentialGuideSection(
        title: '2. Aislamiento del suelo y capas de ropa',
        body:
            'El suelo roba calor corporal mucho más rápido que el aire. Coloca esterillas, cartones '
            'o mantas bajo los sacos de dormir. Viste por capas (base transpirable, capa aislante '
            'y exterior cortaviento) evitando sudar para no enfriarte después.',
      ),
      EssentialGuideSection(
        title: '3. Refugios temporales en exterior',
        body:
            'Elige terreno elevado y seco, nunca en cauces de ríos ni bajo ramas secas o laderas '
            'inestables. Prioriza primero protegerte del viento y la lluvia, luego aislar el suelo '
            'y finalmente reducir el volumen interior para conservar el calor corporal.',
      ),
    ],
  ),
  EssentialGuideSeedEntry(
    filename: 'esencial_preparacion_emergencias.txt',
    title: 'Preparación ante apagones y mochila 72 h',
    category: DocumentCategories.preparedness,
    sections: <EssentialGuideSection>[
      EssentialGuideSection(
        title: '1. Kit esencial de apagón en domicilio',
        body:
            'Prepara en un lugar fijo: linterna LED y pilas de repuesto, frontal para manos libres, '
            'radio a pilas o dinamo (FM/AM), baterías externas cargadas, agua potable, alimentos '
            'no perecederos con abridor manual, efectivo en billetes pequeños y silbato.',
      ),
      EssentialGuideSection(
        title: '2. Gestión de nevera y alimentos',
        body:
            'Durante un corte eléctrico mantén cerradas nevera y congelador: la nevera conserva '
            'el frío unas 4 horas y un congelador lleno hasta 48 horas (24 h si está medio vacío). '
            'Consume primero los productos frescos y reserva las conservas para el final.',
      ),
      EssentialGuideSection(
        title: '3. Plan familiar sin telecomunicaciones',
        body:
            'Acuerda con antelación dos puntos de encuentro (uno cerca de casa y otro fuera del '
            'barrio), copia en papel los teléfonos importantes y los documentos de identidad, '
            'y define quién recoge a menores o personas dependientes si cae la red móvil.',
      ),
    ],
  ),
  EssentialGuideSeedEntry(
    filename: 'esencial_seguridad_basica.txt',
    title: 'Seguridad eléctrica, gas y monóxido de carbono',
    category: DocumentCategories.safety,
    sections: <EssentialGuideSection>[
      EssentialGuideSection(
        title: '1. Protección eléctrica en apagones',
        body:
            'Desenchufa electrodomésticos sensibles (ordenadores, TV, nevera) para protegerlos de '
            'picos de tensión cuando regrese la luz; deja una sola lámpara encendida para saber '
            'cuándo se ha restablecido el suministro. Nunca conectes un generador al enchufe de casa.',
      ),
      EssentialGuideSection(
        title: '2. Prevención de monóxido de carbono (CO)',
        body:
            'El monóxido de carbono es incoloro, inodoro y mortal. Nunca uses generadores, barbacoas, '
            'hornillos de camping ni braseros en interiores, garajes o patios cerrados. Mantén siempre '
            'ventilación cruzada si utilizas calefactores de combustión homologados.',
      ),
      EssentialGuideSection(
        title: '3. Velas, gas e higiene segura',
        body:
            'Evita velas sin vigilancia (usa LED siempre que sea posible). Si hueles a gas, no '
            'accione interruptores ni llames dentro: cierra la llave general, ventila abriendo '
            'ventanas y sal del edificio. Lávate las manos con agua y jabón o gel hidroalcohólico.',
      ),
    ],
  ),
  EssentialGuideSeedEntry(
    filename: 'esencial_proteccion_civil.txt',
    title: 'Protección civil y comunicaciones sin red (España)',
    category: DocumentCategories.civilProtection,
    sections: <EssentialGuideSection>[
      EssentialGuideSection(
        title: '1. Avisos oficiales y radio de emergencia',
        body:
            'Si caen Internet y la telefonía móvil, la radio AM/FM a pilas es el principal canal '
            'oficial de información. Sintoniza emisoras nacionales/autonómicas (RNE) y atiende a '
            'posibles alertas oficiales ES-Alert que pueden llegar al móvil aunque no tengas datos.',
      ),
      EssentialGuideSection(
        title: '2. Número único 112 y comunicación breve',
        body:
            'En España y la UE el número de emergencias es el 112 (requiere cobertura de una red '
            'compatible, aunque sea de otro operador). Al comunicar, prioriza: qué ha ocurrido, '
            'ubicación exacta o coordenadas GPS, número de heridos y estado aparente.',
      ),
      EssentialGuideSection(
        title: '3. Ahorro de batería y radio PMR446',
        body:
            'Activa modo ahorro extremo o modo avión si no hay cobertura (buscar señal agota la '
            'batería rápido). Los walkie-talkies PMR446 de uso libre permiten comunicarse en corto '
            'alcance sin infraestructura. El canal 7 subtono 7 (7-7) suele usarse en montaña como '
            'referencia no oficial.',
      ),
    ],
  ),
  EssentialGuideSeedEntry(
    filename: 'esencial_radio_emergencias.txt',
    title: 'Radio en emergencias: protocolo, escucha y redes',
    category: DocumentCategories.civilProtection,
    sections: <EssentialGuideSection>[
      EssentialGuideSection(
        title: '1. Escucha oficial y ahorro de energía',
        body:
            'Ante un apagón o caída de telefonía móvil, prioriza la escucha de radio AM/FM a pilas '
            'o dinamo (especialmente RNE y emisoras autonómicas/locales). Si usas un transceptor '
            'o walkie, escucha antes de transmitir y mantén el volumen moderado: recibir consume '
            'mucha menos batería que emitir.',
      ),
      EssentialGuideSection(
        title: '2. Disciplina de tráfico y mensaje breve',
        body:
            'Pulsa el botón PTT y espera 1 segundo antes de empezar a hablar para no cortar la '
            'primera sílaba. Habla claro, pausado y con mensajes cortos. En una emergencia indica '
            'en este orden: 1) Quién llamas y tu indicativo o nombre; 2) Qué ha ocurrido; '
            '3) Ubicación exacta o coordenadas GPS; 4) Número de personas afectadas y estado '
            'aparente; 5) Canal o frecuencia donde quedas a la escucha.',
      ),
      EssentialGuideSection(
        title: '3. Alfabeto fonético internacional (ITU/OACI)',
        body:
            'Para deletrear nombres, matrículas o localidades con mala señal usa el alfabeto '
            'fonético: A-Alfa, B-Bravo, C-Charlie, D-Delta, E-Eco, F-Foxtrot, G-Golf, H-Hotel, '
            'I-India, J-Juliet, K-Kilo, L-Lima, M-Mike, N-November, O-Oscar, P-Papa, Q-Quebec, '
            'R-Romeo, S-Sierra, T-Tango, U-Uniform, V-Victor, W-Whiskey, X-Xray, Y-Yankee, Z-Zulu. '
            'Los números se dicen dígito a dígito (por ejemplo, «4-1-2»).',
      ),
      EssentialGuideSection(
        title: '4. Qué hacer ante interferencias o saturación',
        body:
            'No repitas llamadas seguidas si no hay respuesta; deja 30–60 segundos entre intentos '
            'para no saturar el canal ni agotar la batería. Si hay una red dirigida por un control '
            '(Netcontrol), transmite solo cuando te den paso o para tráfico prioritario de socorro. '
            'Lleva papel y lápiz junto a la radio para anotar horas, coordenadas y avisos.',
      ),
      EssentialGuideSection(
        title: '5. Redes de emergencia en España (REMER y URE)',
        body:
            'En España existen la REMER (Red Radio de Emergencia de Protección Civil, dependiente '
            'del Ministerio del Interior) y el área de emergencias EMCOM de la Unión de '
            'Radioaficionados Españoles (URE). Para transmitir en bandas de radioaficionado se '
            'requiere licencia oficial, pero escuchar es libre con receptores adecuados.',
      ),
    ],
  ),
  EssentialGuideSeedEntry(
    filename: 'esencial_pmr446_guia.txt',
    title: 'Walkie-talkies PMR446 en España: uso y 16 canales',
    category: DocumentCategories.civilProtection,
    sections: <EssentialGuideSection>[
      EssentialGuideSection(
        title: '1. Requisitos legales de uso libre en España/UE',
        body:
            'PMR446 es una banda de uso común sin licencia en España y la UE (446,000 a 446,200 MHz). '
            'Para ser legal el equipo debe cumplir: potencia máxima de 0,5 W (500 mW ERP), '
            'antena fija integrada no desmontable y sin exclusividad de canal (cualquiera puede '
            'escuchar). Los equipos de más de 0,5 W o con antena intercambiable no son de uso libre.',
      ),
      EssentialGuideSection(
        title: '2. Tabla de los 16 canales analógicos PMR446',
        body:
            'CH1: 446.00625 MHz | CH2: 446.01875 MHz | CH3: 446.03125 MHz | CH4: 446.04375 MHz | '
            'CH5: 446.05625 MHz | CH6: 446.06875 MHz | CH7: 446.08125 MHz | CH8: 446.09375 MHz | '
            'CH9: 446.10625 MHz | CH10: 446.11875 MHz | CH11: 446.13125 MHz | CH12: 446.14375 MHz | '
            'CH13: 446.15625 MHz | CH14: 446.16875 MHz | CH15: 446.18125 MHz | CH16: 446.19375 MHz. '
            'Los equipos antiguos solo disponen de los canales 1 al 8.',
      ),
      EssentialGuideSection(
        title: '3. Subtonos CTCSS/DCS y mitos de privacidad',
        body:
            'Los subtonos (códigos CTCSS o DCS) no cifran ni hacen privada la conversación: solo '
            'silencian tu altavoz frente a quien no envíe ese mismo tono. Cualquiera sin subtono '
            '(subtono 0) puede oírte igual. En una emergencia general, quita el subtono (0) para '
            'escuchar y ser escuchado por cualquier persona en ese canal.',
      ),
      EssentialGuideSection(
        title: '4. Canal de referencia y límites en emergencias',
        body:
            'Los PMR446 no tienen un canal oficial de socorro reconocido por el 112 ni conectan '
            'con las redes profesionales de rescate (TETRA). De forma informal, muchos grupos de '
            'montaña y particulares usan el canal 7 subtono 7 (7-7) como escucha de aviso. '
            'Recuerda: un PMR446 complementa la comunicación de grupo, pero no sustituye al 112 '
            'ni a una baliza satélite en alta montaña.',
      ),
      EssentialGuideSection(
        title: '5. Cómo maximizar el alcance con 0,5 W',
        body:
            'El alcance real depende de la línea de vista (de cientos de metros en ciudad a 1–3 km '
            'en bosque o campo abierto, y mucho más entre cumbres). Sube a un punto elevado, '
            'aléjate de muros/vehículos metálicos, mantén la antena en vertical y abre el squelch '
            '(modo monitor) si sospechas que llega una señal muy débil.',
      ),
    ],
  ),
  EssentialGuideSeedEntry(
    filename: 'esencial_meshtastic_guia.txt',
    title: 'Meshtastic en España: configuración EU_868 y emergencias',
    category: DocumentCategories.civilProtection,
    sections: <EssentialGuideSection>[
      EssentialGuideSection(
        title: '1. Qué es Meshtastic (y qué NO es)',
        body:
            'Meshtastic es una red mallada (mesh) basada en radio LoRa de muy bajo consumo que '
            'permite enviar mensajes de texto cortos y posiciones GPS sin móvil ni Internet. '
            'Cada nodo retransmite automáticamente paquetes de otros nodos cercanos. No sirve para '
            'voz, fotos ni videollamadas: su ancho de banda es muy bajo (~1 kbps) para priorizar '
            'alcance y autonomía.',
      ),
      EssentialGuideSection(
        title: '2. Configuración legal en España (EU_868 y LongFast)',
        body:
            'Configura siempre la región como EU_868 (banda ISM libre europea de 868 MHz). '
            'El firmware aplica automáticamente los límites de potencia y de tiempo de emisión '
            '(duty cycle). Usa el ajuste de módem LongFast en el canal principal: es el estándar '
            'compatible con la mayoría de nodos en España.',
      ),
      EssentialGuideSection(
        title: '3. Canales: malla pública y grupo familiar cifrado',
        body:
            'Mantén el canal primario (Primary) en LongFast por defecto para integrarte en la red '
            'local y permitir saltos. Añade un canal secundario (Secondary) con una clave propia '
            'AES-256 compartida solo con tu familia o grupo: los mensajes viajarán por la misma '
            'malla pública pero cifrados de extremo a extremo para vuestro grupo.',
      ),
      EssentialGuideSection(
        title: '4. Ajustes clave para apagón y emergencia',
        body:
            '1) Hop Limit (saltos): 3 o 4 en zonas urbanas/llanas (máx. 7 en zonas muy despejadas). '
            '2) Posición GPS: intervalo moderado (15–30 min en estático) para no saturar el canal; '
            'fija la posición (Fixed) en nodos en azotea. '
            '3) Rol del nodo: usa CLIENT para equipos portátiles; evita poner ROUTER salvo en una '
            'cumbre o punto dominante. '
            '4) Sin Internet: desactiva o no dependas de MQTT en una crisis real; el enlace válido '
            'es radiofrecuencia pura (RF).',
      ),
      EssentialGuideSection(
        title: '5. Antenas 868 MHz y precauciones críticas',
        body:
            'Usa únicamente antenas sintonizadas para 868 MHz (las de 915 MHz americanas rinden mal '
            'en España y pueden dañar la etapa RF). NUNCA enciendas ni transmitas con un nodo LoRa '
            'o Meshtastic sin la antena bien roscada. La altura y la línea de vista multiplican el '
            'alcance mucho más que la potencia.',
      ),
    ],
  ),
  EssentialGuideSeedEntry(
    filename: 'esencial_reparacion_radios.txt',
    title: 'Mantenimiento y reparación básica de radios, PMR y nodos',
    category: DocumentCategories.safety,
    sections: <EssentialGuideSection>[
      EssentialGuideSection(
        title: '1. Diagnóstico rápido por síntomas',
        body:
            '• No enciende: revisa carga/polaridad de pilas, contactos sulfatados, fusible de '
            'alimentación o cable USB defectuoso (prueba solo carga lenta 5 V). '
            '• Enciende pero no recibe: comprueba canal, subtono en 0, volumen, squelch abierto '
            '(botón monitor) y estado de la antena. '
            '• Recibe pero no transmite: batería baja, botón PTT dañado/sucio o bloqueo de '
            'teclado activo. '
            '• Alcance muy corto: antena suelta, conector dañado, frecuencia/región incorrecta '
            '(p. ej. 915 vs 868 MHz) o batería al límite.',
      ),
      EssentialGuideSection(
        title: '2. Pilas, baterías y contactos sulfatados',
        body:
            'No almacenes pilas alcalinas dentro de radios guardadas meses: pueden sulfatarse y '
            'corroer la placa. Usa NiMH de baja autodescarga o guarda las alcalinas aparte. '
            'Si un contacto tiene costra blanca/verdosa, retira las pilas, raspa suavemente con '
            'una goma dura o cepillo y limpia con alcohol isopropílico (deja secar antes de poner '
            'pilas nuevas). Descarta de inmediato cualquier batería Li-Ion/18650 hinchada, '
            'perforada o con olor químico.',
      ),
      EssentialGuideSection(
        title: '3. Antenas y conectores (SMA / RP-SMA)',
        body:
            'En equipos con antena desmontable (nodos Meshtastic/LoRa o VHF/UHF) verifica que el '
            'conector coincida: SMA vs RP-SMA (el pin central debe encajar en el hueco, nunca '
            'forzar). No enrosques en exceso ni dobles la base. Si la placa lleva conector U.FL '
            'interno, revisa que no se haya soltado tras un golpe. En PMR446 mantén la antena fija '
            'original para conservar estanqueidad y legalidad.',
      ),
      EssentialGuideSection(
        title: '4. Humedad, agua y golpes',
        body:
            'Si un equipo se moja: apágalo de inmediato y retira la batería/pilas. No lo pongas a '
            'cargar ni pulses el PTT. Si fue agua salada o muy sucia, enjuaga brevemente con agua '
            'destilada o alcohol isopropílico. Sécalo al aire en zona templada y ventilada durante '
            '24–48 horas (con gel de sílice si tienes). Evita secadores muy calientes y no confíes '
            'en el arroz (deja polvo y almidón en conectores y micrófono).',
      ),
      EssentialGuideSection(
        title: '5. Kit mínimo de mantenimiento de comunicaciones',
        body:
            'Guarda junto a tus radios: pilas de repuesto fuera del aparato, cable USB de datos '
            '(no solo de carga, necesario para reflashear Meshtastic), adaptador de mechero 12 V, '
            'cinta aislante/vulcanizada para proteger conectores exteriores, pequeño destornillador '
            'de precisión, toallita o alcohol isopropílico y una tarjeta en papel con tus canales, '
            'subtonos y clave PSK de emergencia.',
      ),
    ],
  ),
];
