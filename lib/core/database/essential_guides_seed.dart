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
];
