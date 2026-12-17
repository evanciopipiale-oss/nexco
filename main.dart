// NEXCO - App móvil (Flutter) + Firebase (Authentication + Cloud Firestore)
//
// Antes de compilar:
//   1) flutter pub add firebase_core firebase_auth cloud_firestore
//   2) dart pub global activate flutterfire_cli && flutterfire configure
//      (genera lib/firebase_options.dart)
//   3) Sigue GUIA_FIREBASE.md (reglas de Firestore + carga inicial de datos)
//
// Usuarios: el tutor entra con la MATRÍCULA de su hijo/a y el perfecto con su ID
// de empleado. Las contraseñas viven en Firebase Authentication (no en el código).

import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'firebase_options.dart';

final GlobalKey<ScaffoldMessengerState> mensajeroKey =
GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const NexcoApp());
}

class NexcoApp extends StatelessWidget {
  const NexcoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NEXCO',
      scaffoldMessengerKey: mensajeroKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1E9E4A),
        scaffoldBackgroundColor: N.bg1,
      ),
      home: const ArranquePage(),
    );
  }
}

/* ================================================================== */
/* PALETA                                                              */
/* ================================================================== */

class N {
  static const bg1 = Color(0xFFF7FAFF);
  static const bg2 = Color(0xFFE8F0FA);
  static const grey = Color(0xFFE3E3E6);
  static const ink = Color(0xFF14141F);

  static const lightBlue = Color(0xFFD5E9F0);
  static const lime = Color(0xFFBFFF72);
  static const green = Color(0xFF1E9E4A);
  static const darkGreen = Color(0xFF1E5E3A);
  static const gold = Color(0xFFE0A84F);

  static const pink = Color(0xFFFFC7DD);
  static const pinkDark = Color(0xFFE8176B);
  static const mint = Color(0xFFC9F7C9);
  static const sky = Color(0xFFBDE3FF);
  static const skyDark = Color(0xFF0A4FD6);
  static const sand = Color(0xFFFFE49A);
  static const orange = Color(0xFFF08A00);
  static const red = Color(0xFFC0304F);

  static const teal1 = Color(0xFF14416E);
  static const teal2 = Color(0xFF127A82);

  static const supportEmail = 'nexcopapantla@gmail.com';
}

/* ================================================================== */
/* UTILIDADES DE FECHA / TEXTO                                         */
/* ================================================================== */

const List<String> _meses = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio',
  'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre'
];
const List<String> _mesesCorto = [
  'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'
];

String _dos(int n) => n.toString().padLeft(2, '0');
String fmtFecha(DateTime d) => '${_dos(d.day)}/${_dos(d.month)}/${d.year}';
String fmtCorta(DateTime d) => '${_dos(d.day)} ${_mesesCorto[d.month - 1]} ${d.year}';
String claveDia(DateTime d) => '${d.year}-${_dos(d.month)}-${_dos(d.day)}';
bool mismoDia(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String fmtHora(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final ap = d.hour >= 12 ? 'PM' : 'AM';
  return '${_dos(h)}:${_dos(d.minute)} $ap';
}

String fechaMensaje(DateTime d) {
  if (mismoDia(d, DateTime.now())) return 'Hoy - ${fmtHora(d)}';
  return '${fmtCorta(d)} - ${fmtHora(d)}';
}

String sinAcentos(String s) {
  const con = 'áéíóúüñÁÉÍÓÚÜÑ';
  const sin = 'aeiouunAEIOUUN';
  var r = s;
  for (int i = 0; i < con.length; i++) {
    r = r.replaceAll(con[i], sin[i]);
  }
  return r.toLowerCase();
}


String nombreSemestre(int n) {
  const nombres = ['', '1er', '2do', '3er', '4to', '5to', '6to'];
  if (n < 1 || n > 6) return 'plantel';
  return '${nombres[n]} Semestre';
}

/// [1, 2] -> '1er y 2do semestre'
String textoSemestres(List<int> s) {
  const n = ['', '1er', '2do', '3er', '4to', '5to', '6to'];
  final t = s.where((x) => x >= 1 && x <= 6).map((x) => n[x]).toList();
  if (t.isEmpty) return 'plantel';
  return '${t.join(' y ')} semestre';
}

List<int> listaSemestres(dynamic v) =>
    v is Iterable ? v.map((e) => (e as num).toInt()).toList() : <int>[];

String primerGrupo() {
  final g = AppData.i.misGrupos;
  return g.isEmpty ? '' : g.first;
}

String primerAlumno(String grupo) {
  final l = AppData.i.alumnosDeGrupo(grupo);
  return l.isEmpty ? '' : l.first.matricula;
}

/// Pantalla que se muestra si el perfecto todavía no tiene alumnos asignados.
Widget sinAlumnosPage(BuildContext context, Usuario u, IconData icono, String titulo) {
  return NexcoScaffold(
    children: [
      ..._cabeceraPrefecto(context, u, icono, titulo, 'Sin alumnos asignados'),
      const Panel(
        titulo: 'NO HAY ALUMNOS EN TU CUENTA',
        icono: Icons.info_outline_rounded,
        fondo: Color(0xFFFFF3E0),
        borde: N.orange,
        children: [
          Text(
              'Tu usuario no tiene alumnos asignados todavía. Corre el script seed.js, publica las reglas de Firestore y vuelve a iniciar sesión.'),
        ],
      ),
    ],
  );
}

/// '301-INFO' -> '3er Semestre - 301-INFO'
String etiquetaGrupo(String g) {
  if (g.isEmpty) return g;
  final n = int.tryParse(g[0]);
  const nombres = ['', '1er', '2do', '3er', '4to', '5to', '6to'];
  if (n == null || n < 1 || n > 6) return g;
  return '${nombres[n]} Semestre - $g';
}

/* ================================================================== */
/* MODELOS                                                             */
/* ================================================================== */

enum TipoAcceso { prefecto, tutor }

enum EstadoAsistencia { asistio, falta, retardo }

enum TipoDoc { reporte, amonestacion, aviso }

enum CategoriaMsg { urgente, oficial, control, evento }

extension TipoDocX on TipoDoc {
  String get etiqueta {
    if (this == TipoDoc.reporte) return 'Reporte de conducta';
    if (this == TipoDoc.amonestacion) return 'Amonestación';
    return 'Aviso / Citatorio';
  }
}

class Usuario {
  final String id; // ID de empleado (perfecto) o matrícula (tutor)
  final String nombre; // apellido para el saludo
  final TipoAcceso tipo;
  final List<int> semestres; // semestres a cargo del perfecto (ej. [1, 2])
  const Usuario({
    required this.id,
    required this.nombre,
    required this.tipo,
    this.semestres = const <int>[],
  });
}

class Tutor {
  final String id;
  final String nombre;
  final String apellido;
  final String telefono;
  final String correo;
  final String estatus;
  const Tutor({
    required this.id,
    required this.nombre,
    required this.apellido,
    required this.telefono,
    required this.correo,
    this.estatus = 'Activo',
  });

  factory Tutor.fromMap(String id, Map<String, dynamic> d) => Tutor(
    id: id,
    nombre: (d['nombre'] ?? '') as String,
    apellido: (d['apellido'] ?? '') as String,
    telefono: (d['telefono'] ?? '') as String,
    correo: (d['correo'] ?? '') as String,
    estatus: (d['estatus'] ?? 'Activo') as String,
  );
}

class Alumno {
  final String matricula;
  final String nombre;
  final String apellido1;
  final String apellido2;
  final String grupo;
  final String tutorId;
  final String perfecto; // ID del perfecto responsable
  String pin;
  Alumno({
    required this.matricula,
    required this.nombre,
    required this.apellido1,
    required this.apellido2,
    required this.grupo,
    required this.tutorId,
    this.perfecto = '',
    this.pin = '0000',
  });

  factory Alumno.fromMap(String matricula, Map<String, dynamic> d) => Alumno(
    matricula: matricula,
    nombre: (d['nombre'] ?? '') as String,
    apellido1: (d['apellido1'] ?? '') as String,
    apellido2: (d['apellido2'] ?? '') as String,
    grupo: (d['grupo'] ?? '') as String,
    tutorId: (d['tutorId'] ?? '') as String,
    perfecto: (d['perfecto'] ?? '') as String,
    pin: (d['pin'] ?? '0000') as String,
  );

  String get completo => '$apellido1 $apellido2, $nombre';
  String get nombreCompleto => '$nombre $apellido1 $apellido2';
  String get corto {
    final inicial = apellido2.isEmpty ? '' : ' ${apellido2[0]}.';
    return '$apellido1$inicial, $nombre';
  }
}

class RegistroAsistencia {
  EstadoAsistencia estado;
  bool justificada;
  String motivo;
  RegistroAsistencia(this.estado, {this.justificada = false, this.motivo = ''});
}

class Reporte {
  final String id;
  final String matricula;
  final DateTime fecha;
  final TipoDoc tipo;
  final String titulo;
  final String descripcion;
  final String sancion;
  final String autor;
  final bool grave;
  bool firmado;
  bool resuelto;
  Reporte({
    required this.id,
    required this.matricula,
    required this.fecha,
    required this.tipo,
    required this.titulo,
    required this.descripcion,
    required this.sancion,
    required this.autor,
    this.grave = false,
    this.firmado = false,
    this.resuelto = false,
  });
}

class Mensaje {
  final String id;
  final String titulo;
  final String cuerpo;
  final String remitente;
  final CategoriaMsg categoria;
  final DateTime fecha;
  final bool requiereConfirmacion;
  final Set<String> destinos;
  final Set<String> leidos = <String>{};
  final Set<String> confirmados = <String>{};
  Mensaje({
    required this.id,
    required this.titulo,
    required this.cuerpo,
    required this.remitente,
    required this.categoria,
    required this.fecha,
    required this.destinos,
    this.requiereConfirmacion = false,
  });
}

class Cita {
  final String matricula;
  final DateTime fecha;
  final String motivo;
  final DateTime creada;
  Cita({
    required this.matricula,
    required this.fecha,
    required this.motivo,
    DateTime? creada,
  }) : creada = creada ?? DateTime.now();
}

/* ================================================================== */
/* DATOS COMPARTIDOS (Cloud Firestore)                                 */
/* ================================================================== */
/// Mantiene en memoria lo que llega de Firestore y escribe los cambios.
/// Las pantallas usan estos mismos métodos de siempre.
class AppData extends ChangeNotifier {
  AppData._();
  static final AppData i = AppData._();

  // Semestres activos: 1, 3 y 5. Para agregar el 2, 4 y 6 después, añade aquí sus grupos
  // (ej. '201-INFO') y sus alumnos/tutores más abajo.
  static const List<String> grupos = [
    '101-INFO', '102-INFO', '103-INFO',
    '104-INFO', '105-INFO', '106-INFO',
    '301-INFO', '302-INFO', '303-INFO',
    '304-INFO', '305-INFO', '306-INFO',
    '501-INFO', '502-INFO', '503-INFO',
    '504-INFO', '505-INFO', '506-INFO',
  ];
  static const String destTodos = 'Todos los Padres y Tutores';
  static const String destPendientes = 'Tutores con reportes pendientes de firma';

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  List<Tutor> tutores = <Tutor>[];
  List<Alumno> alumnos = <Alumno>[];
  final Map<String, Map<String, RegistroAsistencia>> asistencias = {};
  List<Reporte> reportes = <Reporte>[];
  List<Mensaje> mensajes = <Mensaje>[];
  List<Cita> citas = <Cita>[];
  String perfectoId = ''; // ID del perfecto que inició sesión

  /// Grupos de los alumnos que tiene a cargo el usuario actual.
  List<String> get misGrupos {
    final g = alumnos.map((a) => a.grupo).toSet().toList();
    g.sort();
    return g;
  }

  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> _subs = [];

  /* ---------- conexión ---------- */

  Future<void> _detener() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  void _limpiar() {
    tutores = <Tutor>[];
    alumnos = <Alumno>[];
    asistencias.clear();
    reportes = <Reporte>[];
    mensajes = <Mensaje>[];
    citas = <Cita>[];
  }

  Future<void> _escuchar(
      Query<Map<String, dynamic>> q,
      void Function(QuerySnapshot<Map<String, dynamic>> snap) alRecibir,
      ) {
    final c = Completer<void>();
    final sub = q.snapshots().listen(
          (snap) {
        alRecibir(snap);
        notifyListeners();
        if (!c.isCompleted) c.complete();
      },
      onError: (Object e) {
        debugPrint('Firestore: $e');
        if (!c.isCompleted) c.completeError(e);
      },
    );
    _subs.add(sub);
    return c.future;
  }

  /// Se llama después de iniciar sesión. Espera los primeros datos.
  Future<void> iniciar(Usuario u, String tutorId) async {
    await _detener();
    _limpiar();
    perfectoId = u.tipo == TipoAcceso.prefecto ? u.id : '';
    if (u.tipo == TipoAcceso.prefecto) {
      final yo = u.id;
      await Future.wait([
        _escuchar(_db.collection('alumnos').where('perfecto', isEqualTo: yo), _alAlumnos),
        _escuchar(_db.collection('tutores').where('perfecto', isEqualTo: yo), _alTutores),
        _escuchar(_db.collection('reportes').where('perfecto', isEqualTo: yo), _alReportes),
        _escuchar(_db.collection('mensajes').where('perfectos', arrayContains: yo),
            _alMensajes),
        _escuchar(_db.collection('citas').where('perfecto', isEqualTo: yo), _alCitas),
      ]);
    } else {
      final mat = u.id;
      await Future.wait([
        _escuchar(_db.collection('alumnos').where(FieldPath.documentId, isEqualTo: mat),
            _alAlumnos),
        _escuchar(_db.collection('tutores').where(FieldPath.documentId, isEqualTo: tutorId),
            _alTutores),
        _escuchar(_db.collection('asistencias').where('matricula', isEqualTo: mat),
                (s) => _alAsistenciasTutor(s, mat)),
        _escuchar(_db.collection('reportes').where('matricula', isEqualTo: mat),
            _alReportes),
        _escuchar(_db.collection('mensajes').where('destinos', arrayContains: mat),
            _alMensajes),
      ]);
    }
  }

  Future<void> cerrarSesion() async {
    await _detener();
    _limpiar();
    await FirebaseAuth.instance.signOut();
  }

  /* ---------- lectura de documentos ---------- */

  DateTime _fecha(dynamic v) => v is Timestamp ? v.toDate() : DateTime.now();

  Set<String> _set(dynamic v) =>
      v is Iterable ? v.map((e) => e.toString()).toSet() : <String>{};

  void _alAlumnos(QuerySnapshot<Map<String, dynamic>> s) {
    alumnos = s.docs.map((d) => Alumno.fromMap(d.id, d.data())).toList()
      ..sort((a, b) => a.completo.compareTo(b.completo));
  }

  void _alTutores(QuerySnapshot<Map<String, dynamic>> s) {
    tutores = s.docs.map((d) => Tutor.fromMap(d.id, d.data())).toList();
  }

  void _alReportes(QuerySnapshot<Map<String, dynamic>> s) {
    reportes = s.docs.map((d) {
      final x = d.data();
      return Reporte(
        id: d.id,
        matricula: (x['matricula'] ?? '') as String,
        fecha: _fecha(x['fecha']),
        tipo: TipoDoc.values
            .firstWhere((t) => t.name == x['tipo'], orElse: () => TipoDoc.reporte),
        titulo: (x['titulo'] ?? '') as String,
        descripcion: (x['descripcion'] ?? '') as String,
        sancion: (x['sancion'] ?? '') as String,
        autor: (x['autor'] ?? '') as String,
        grave: (x['grave'] ?? false) as bool,
        firmado: (x['firmado'] ?? false) as bool,
        resuelto: (x['resuelto'] ?? false) as bool,
      );
    }).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
  }

  void _alMensajes(QuerySnapshot<Map<String, dynamic>> s) {
    mensajes = s.docs.map((d) {
      final x = d.data();
      final m = Mensaje(
        id: d.id,
        titulo: (x['titulo'] ?? '') as String,
        cuerpo: (x['cuerpo'] ?? '') as String,
        remitente: (x['remitente'] ?? '') as String,
        categoria: CategoriaMsg.values.firstWhere((c) => c.name == x['categoria'],
            orElse: () => CategoriaMsg.oficial),
        fecha: _fecha(x['fecha']),
        requiereConfirmacion: (x['requiereConfirmacion'] ?? false) as bool,
        destinos: _set(x['destinos']),
      );
      m.leidos.addAll(_set(x['leidos']));
      m.confirmados.addAll(_set(x['confirmados']));
      return m;
    }).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
  }

  void _alCitas(QuerySnapshot<Map<String, dynamic>> s) {
    citas = s.docs.map((d) {
      final x = d.data();
      return Cita(
        matricula: (x['matricula'] ?? '') as String,
        fecha: _fecha(x['fecha']),
        motivo: (x['motivo'] ?? '') as String,
        creada: _fecha(x['creada']),
      );
    }).toList()
      ..sort((a, b) => a.creada.compareTo(b.creada));
  }

  RegistroAsistencia _registroDe(Map<String, dynamic> x) {
    final est = EstadoAsistencia.values.firstWhere((e) => e.name == x['estado'],
        orElse: () => EstadoAsistencia.asistio);
    return RegistroAsistencia(est,
        justificada: (x['justificada'] ?? false) as bool,
        motivo: (x['motivo'] ?? '') as String);
  }

  void _alAsistenciasTutor(QuerySnapshot<Map<String, dynamic>> s, String mat) {
    final mapa = <String, RegistroAsistencia>{};
    for (final d in s.docs) {
      final x = d.data();
      mapa[(x['fecha'] ?? '') as String] = _registroDe(x);
    }
    asistencias[mat] = mapa;
  }

  /// Perfecto: baja de Firestore la asistencia de un día.
  Future<void> cargarDia(DateTime d) async {
    final k = claveDia(d);
    try {
      final snap = await _db
          .collection('asistencias')
          .where('fecha', isEqualTo: k)
          .where('perfecto', isEqualTo: perfectoId)
          .get();
      for (final doc in snap.docs) {
        final x = doc.data();
        final mat = (x['matricula'] ?? '') as String;
        asistencias.putIfAbsent(mat, () => <String, RegistroAsistencia>{})[k] =
            _registroDe(x);
      }
      notifyListeners();
    } catch (e) {
      _avisarError(e);
    }
  }

  /* ---------- escritura ---------- */

  void _avisarError(Object e) {
    debugPrint('Firestore: $e');
    mensajeroKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.red.shade700,
        content: const Text('No se pudo guardar. Revisa tu conexión o tus permisos.'),
      ));
  }

  Future<void> _escribir(Future<void> Function() accion) async {
    try {
      await accion();
    } catch (e) {
      _avisarError(e);
    }
  }

  /* ---------- consultas ---------- */

  Alumno? alumno(String matricula) {
    for (final a in alumnos) {
      if (a.matricula == matricula) return a;
    }
    return null;
  }

  Tutor? tutorDe(Alumno a) {
    for (final t in tutores) {
      if (t.id == a.tutorId) return t;
    }
    return null;
  }

  List<Alumno> alumnosDeGrupo(String g) => alumnos.where((a) => a.grupo == g).toList();

  List<Alumno> alumnosDeTutor(String tutorId) =>
      alumnos.where((a) => a.tutorId == tutorId).toList();

  void cambiarPin(Alumno a, String pin) {
    a.pin = pin;
    notifyListeners();
    unawaited(_escribir(() => _db.collection('alumnos').doc(a.matricula).update({'pin': pin})));
  }

  /* ---------- asistencias ---------- */

  RegistroAsistencia? registro(String matricula, DateTime d) =>
      asistencias[matricula]?[claveDia(d)];

  void guardarAsistencia(DateTime d, Map<String, EstadoAsistencia> estados) {
    final k = claveDia(d);
    final batch = _db.batch();
    estados.forEach((mat, est) {
      final mapa = asistencias.putIfAbsent(mat, () => <String, RegistroAsistencia>{});
      final previo = mapa[k];
      if (previo != null && previo.estado == est) return;
      mapa[k] = RegistroAsistencia(est);
      batch.set(_db.collection('asistencias').doc('${mat}_$k'), {
        'matricula': mat,
        'perfecto': perfectoId,
        'fecha': k,
        'estado': est.name,
        'justificada': false,
        'motivo': '',
      });
    });
    notifyListeners();
    unawaited(_escribir(() => batch.commit()));
  }

  void justificar(String matricula, DateTime d, String motivo) {
    final r = registro(matricula, d);
    if (r == null) return;
    r.justificada = true;
    r.motivo = motivo;
    notifyListeners();
    final id = '${matricula}_${claveDia(d)}';
    unawaited(_escribir(() => _db
        .collection('asistencias')
        .doc(id)
        .update({'justificada': true, 'motivo': motivo})));
  }

  /// [asistencias, faltas, retardos]
  List<int> conteo(String matricula) {
    int a = 0, f = 0, r = 0;
    final mapa = asistencias[matricula] ?? <String, RegistroAsistencia>{};
    for (final reg in mapa.values) {
      if (reg.estado == EstadoAsistencia.asistio) {
        a++;
      } else if (reg.estado == EstadoAsistencia.falta) {
        f++;
      } else {
        r++;
      }
    }
    return [a, f, r];
  }

  List<MapEntry<DateTime, RegistroAsistencia>> incidencias(String matricula) {
    final mapa = asistencias[matricula] ?? <String, RegistroAsistencia>{};
    final lista = <MapEntry<DateTime, RegistroAsistencia>>[];
    mapa.forEach((k, v) {
      if (v.estado != EstadoAsistencia.asistio) {
        lista.add(MapEntry(DateTime.parse(k), v));
      }
    });
    lista.sort((a, b) => b.key.compareTo(a.key));
    return lista;
  }

  /* ---------- reportes ---------- */

  List<Reporte> reportesDe(String matricula) {
    final l = reportes.where((r) => r.matricula == matricula).toList();
    l.sort((a, b) => b.fecha.compareTo(a.fecha));
    return l;
  }

  int pendientesFirma(String matricula) =>
      reportes.where((r) => r.matricula == matricula && !r.firmado).length;

  void agregarReporte({
    required String matricula,
    required String titulo,
    required TipoDoc tipo,
    required bool grave,
    required String descripcion,
    required String sancion,
    required String autor,
  }) {
    final ahora = Timestamp.fromDate(DateTime.now());
    final batch = _db.batch();
    batch.set(_db.collection('reportes').doc(), {
      'matricula': matricula,
      'perfecto': perfectoId,
      'fecha': ahora,
      'tipo': tipo.name,
      'titulo': titulo,
      'descripcion': descripcion,
      'sancion': sancion,
      'autor': autor,
      'grave': grave,
      'firmado': false,
      'resuelto': false,
    });
    // También llega como mensaje al tutor
    batch.set(_db.collection('mensajes').doc(), {
      'titulo': 'Nuevo ${tipo.etiqueta.toLowerCase()}: $titulo',
      'cuerpo':
      'Prefectura registró un documento a nombre de su hijo/a.\n\nFalta: $titulo\nMedida aplicada: $sancion\n\nRevíselo y fírmelo en "Seguimiento disciplinario".',
      'remitente': 'Prefectura',
      'categoria': CategoriaMsg.oficial.name,
      'fecha': ahora,
      'requiereConfirmacion': false,
      'destinos': <String>[matricula],
      'perfectos': <String>[perfectoId],
      'leidos': <String>[],
      'confirmados': <String>[],
    });
    unawaited(_escribir(() => batch.commit()));
  }

  void firmarReporte(Reporte r) {
    r.firmado = true;
    notifyListeners();
    unawaited(_escribir(() => _db.collection('reportes').doc(r.id).update({'firmado': true})));
  }

  /* ---------- mensajes / avisos ---------- */

  List<Mensaje> mensajesPara(String matricula) {
    final hoy = DateTime.now();
    final fin = DateTime(hoy.year, hoy.month, hoy.day, 23, 59, 59);
    final l = mensajes
        .where((m) => m.destinos.contains(matricula) && !m.fecha.isAfter(fin))
        .toList();
    l.sort((a, b) => b.fecha.compareTo(a.fecha));
    return l;
  }

  int noLeidos(String matricula) =>
      mensajesPara(matricula).where((m) => !m.leidos.contains(matricula)).length;

  void marcarLeido(Mensaje m, String matricula) {
    if (!m.leidos.add(matricula)) return;
    notifyListeners();
    unawaited(_escribir(() => _db.collection('mensajes').doc(m.id).update({
      'leidos': FieldValue.arrayUnion([matricula]),
    })));
  }

  void confirmarLectura(Mensaje m, String matricula) {
    m.leidos.add(matricula);
    m.confirmados.add(matricula);
    notifyListeners();
    unawaited(_escribir(() => _db.collection('mensajes').doc(m.id).update({
      'leidos': FieldValue.arrayUnion([matricula]),
      'confirmados': FieldValue.arrayUnion([matricula]),
    })));
  }

  /// Devuelve null si no hay a quién enviarlo.
  Mensaje? enviarAviso({
    required String titulo,
    required String cuerpo,
    required String destino,
    required String grupo,
    required bool urgente,
    required bool confirmacion,
    required DateTime fecha,
    required String autor,
  }) {
    final dest = alumnos
        .where((a) => grupo == 'Todos los grupos' || a.grupo == grupo)
        .where((a) =>
    destino != destPendientes ||
        reportes.any((r) => r.matricula == a.matricula && !r.firmado))
        .map((a) => a.matricula)
        .toSet();
    if (dest.isEmpty) return null;
    final ahora = DateTime.now();
    final publicacion = mismoDia(fecha, ahora)
        ? ahora
        : DateTime(fecha.year, fecha.month, fecha.day, 8, 0);
    final categoria = urgente ? CategoriaMsg.urgente : CategoriaMsg.oficial;
    final ref = _db.collection('mensajes').doc();
    unawaited(_escribir(() => ref.set({
      'titulo': titulo,
      'cuerpo': cuerpo,
      'remitente': autor,
      'categoria': categoria.name,
      'fecha': Timestamp.fromDate(publicacion),
      'requiereConfirmacion': confirmacion,
      'destinos': dest.toList(),
      'perfectos': <String>[perfectoId],
      'leidos': <String>[],
      'confirmados': <String>[],
    })));
    return Mensaje(
      id: ref.id,
      titulo: titulo,
      cuerpo: cuerpo,
      remitente: autor,
      categoria: categoria,
      fecha: publicacion,
      requiereConfirmacion: confirmacion,
      destinos: dest,
    );
  }

  void agregarCita(Cita c) {
    final a = alumno(c.matricula);
    unawaited(_escribir(() => _db.collection('citas').add({
      'matricula': c.matricula,
      'perfecto': a?.perfecto ?? '',
      'fecha': Timestamp.fromDate(c.fecha),
      'motivo': c.motivo,
      'creada': Timestamp.fromDate(DateTime.now()),
    })));
  }
}

/* ================================================================== */
/* AUTENTICACIÓN (Firebase Authentication)                             */
/* ================================================================== */

/// El tutor entra con la MATRÍCULA del alumno y el perfecto con su ID de empleado.
/// Internamente se usa el correo  <usuario>@nexco.app  (no necesita existir).
class AuthService {
  static String ultimoError = '';
  static String ultimoCodigo = '';

  static String get proyecto {
    try {
      return Firebase.app().options.projectId;
    } catch (_) {
      return '?';
    }
  }

  static String correoDe(String id) => '${id.trim().toLowerCase()}@nexco.app';

  static Future<Usuario?> iniciarSesion({
    required String id,
    required String password,
    required TipoAcceso tipo,
  }) async {
    ultimoError = '';
    ultimoCodigo = '';
    final auth = FirebaseAuth.instance;
    try {
      final cred = await auth.signInWithEmailAndPassword(
        email: correoDe(id),
        password: password,
      );
      final uid = cred.user?.uid;
      if (uid == null) return null;

      final doc = await FirebaseFirestore.instance.collection('usuarios').doc(uid).get();
      final d = doc.data();
      if (d == null) {
        ultimoError =
        'La contraseña es correcta, pero el usuario no tiene perfil en Firestore. Corre seed.js o revisa las reglas (proyecto: $proyecto).';
        await auth.signOut();
        return null;
      }
      if (d['rol'] != tipo.name) {
        ultimoError = tipo == TipoAcceso.tutor
            ? 'Ese usuario es perfecto. Entra por "Acceder como perfecto".'
            : 'Ese usuario es tutor. Entra por "Acceder como tutor".';
        await auth.signOut();
        return null;
      }

      final usuario = Usuario(
        id: ((d['matricula'] ?? d['idEmpleado'] ?? id) as String).toUpperCase(),
        nombre: (d['nombre'] ?? '') as String,
        tipo: tipo,
        semestres: listaSemestres(d['semestres']),
      );
      await AppData.i.iniciar(usuario, (d['tutorId'] ?? '') as String);
      return usuario;
    } on FirebaseAuthException catch (e) {
      ultimoCodigo = e.code;
      debugPrint('FirebaseAuth: ${e.code} ${e.message}');
      const malasCredenciales = [
        'invalid-credential',
        'wrong-password',
        'user-not-found',
        'invalid-email',
        'invalid-login-credentials',
      ];
      if (e.code == 'network-request-failed') {
        ultimoError = 'Sin conexión a internet.';
      } else if (e.code == 'too-many-requests') {
        ultimoError = 'Demasiados intentos. Intenta más tarde.';
      } else if (e.code == 'operation-not-allowed' || e.code == 'configuration-not-found') {
        ultimoError =
        'Falta activar "Correo electrónico/contraseña" en Firebase > Authentication (${e.code}).';
      } else if (e.code == 'user-disabled') {
        ultimoError = 'Este usuario está deshabilitado en Firebase.';
      } else if (!malasCredenciales.contains(e.code)) {
        ultimoError = 'Error de Firebase (${e.code}). Proyecto: $proyecto';
      }
      return null;
    } on FirebaseException catch (e) {
      debugPrint('Firebase: ${e.code} ${e.message}');
      ultimoError = e.code == 'permission-denied'
          ? 'Las reglas de Firestore bloquean el acceso. Publica firestore.rules (proyecto: $proyecto).'
          : 'Error del servidor (${e.code}).';
      await auth.signOut();
      return null;
    } catch (e) {
      ultimoError = 'Error inesperado: $e';
      return null;
    }
  }

  /// Si ya hay una sesión guardada en el teléfono, entra directo (sin pedir contraseña).
  static Future<Usuario?> restaurarSesion() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null) return null;
    try {
      final doc =
      await FirebaseFirestore.instance.collection('usuarios').doc(user.uid).get();
      final d = doc.data();
      if (d == null) {
        await auth.signOut();
        return null;
      }
      final tipo = d['rol'] == 'prefecto' ? TipoAcceso.prefecto : TipoAcceso.tutor;
      final usuario = Usuario(
        id: ((d['matricula'] ?? d['idEmpleado'] ?? user.uid) as String).toUpperCase(),
        nombre: (d['nombre'] ?? '') as String,
        tipo: tipo,
        semestres: listaSemestres(d['semestres']),
      );
      await AppData.i.iniciar(usuario, (d['tutorId'] ?? '') as String);
      return usuario;
    } catch (e) {
      debugPrint('No se pudo restaurar la sesión: $e');
      return null; // sin internet o sin permisos: pide entrar de nuevo
    }
  }
}

/* ================================================================== */
/* UTILIDADES DE UI                                                    */
/* ================================================================== */

void abrir(BuildContext context, Widget page) {
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
}

void aviso(BuildContext context, String texto, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? Colors.red.shade700 : N.darkGreen,
      content: Text(texto),
    ));
}

Widget etiqueta(String t) => Padding(
  padding: const EdgeInsets.only(top: 8, bottom: 4),
  child: Text(t, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
);

/// Abre la app de correo con el mensaje listo para escribir y enviar a soporte.
Future<void> escribirASoporte(BuildContext context) async {
  final uri = Uri.parse(
      'mailto:${N.supportEmail}?subject=${Uri.encodeComponent('Soporte NEXCO')}&body=${Uri.encodeComponent('Hola, necesito ayuda con la app NEXCO.\n\n')}');
  var abierto = false;
  try {
    abierto = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    abierto = false;
  }
  if (abierto || !context.mounted) return;
  await Clipboard.setData(const ClipboardData(text: N.supportEmail));
  if (!context.mounted) return;
  aviso(context, 'No se encontró una app de correo. Copié ${N.supportEmail}.', error: true);
}

void dialogoRecuperar(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.lock_reset_rounded, size: 40),
      title: const Text('Recuperar acceso'),
      content: Text(
          'Comunícate con la mesa de ayuda de tu plantel para restablecer tu contraseña o PIN.\n\n${N.supportEmail}'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            abrir(context, const SoportePage());
          },
          child: const Text('Ir a soporte'),
        ),
      ],
    ),
  );
}

/// Tutor: solicitar restablecimiento de PIN
void dialogoPinTutor(BuildContext context, Alumno alumno) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.key_rounded, size: 38),
      title: const Text('Recuperar PIN'),
      content: Text(
          'Se enviará una solicitud a Prefectura para restablecer el PIN de ${alumno.nombreCompleto}. Un perfecto se pondrá en contacto contigo.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            aviso(context, 'Solicitud enviada a Prefectura');
          },
          child: const Text('Solicitar'),
        ),
      ],
    ),
  );
}

/// Perfecto: generar PIN temporal de alumno
class PinAlumnoDialog extends StatefulWidget {
  const PinAlumnoDialog({super.key});
  @override
  State<PinAlumnoDialog> createState() => _PinAlumnoDialogState();
}

class _PinAlumnoDialogState extends State<PinAlumnoDialog> {
  final _c = TextEditingController();
  String _resultado = '';
  bool _error = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _generar() {
    final a = AppData.i.alumno(_c.text.trim().toUpperCase());
    setState(() {
      if (a == null) {
        _error = true;
        _resultado = 'No se encontró esa matrícula.';
      } else {
        _error = false;
        AppData.i.cambiarPin(a, (1000 + Random().nextInt(9000)).toString());
        _resultado = 'PIN temporal de ${a.nombreCompleto}:\n${a.pin}';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Recuperar PIN de alumno'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _c,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
                labelText: 'Matrícula (ej. A22039482)', border: OutlineInputBorder()),
          ),
          if (_resultado.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(_resultado,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: _error ? Colors.red.shade700 : N.darkGreen)),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        FilledButton(onPressed: _generar, child: const Text('Generar PIN')),
      ],
    );
  }
}

void dialogoPinAlumno(BuildContext context) {
  showDialog<void>(context: context, builder: (_) => const PinAlumnoDialog());
}

/* ================================================================== */
/* ARRANQUE (recuerda la sesión) Y CIERRE DE SESIÓN                    */
/* ================================================================== */

class ArranquePage extends StatefulWidget {
  const ArranquePage({super.key});

  @override
  State<ArranquePage> createState() => _ArranquePageState();
}

class _ArranquePageState extends State<ArranquePage> {
  @override
  void initState() {
    super.initState();
    _revisar();
  }

  Future<void> _revisar() async {
    final usuario = await AuthService.restaurarSesion();
    if (!mounted) return;
    final Widget destino = usuario == null
        ? const SeleccionAccesoPage()
        : (usuario.tipo == TipoAcceso.tutor
        ? TutorHomePage(usuario: usuario)
        : PrefectoHomePage(usuario: usuario));
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(builder: (_) => destino),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [N.bg1, N.bg2],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              NexcoLogo(size: 96),
              SizedBox(height: 12),
              Text('NEXCO',
                  style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                      color: N.ink)),
              SizedBox(height: 24),
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> confirmarCerrarSesion(BuildContext context) async {
  final salir = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.logout_rounded, size: 36),
      title: const Text('Cerrar sesión'),
      content: const Text(
          '¿Quieres cerrar tu sesión? La próxima vez tendrás que escribir tu usuario y contraseña.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cerrar sesión')),
      ],
    ),
  );
  if (salir != true || !context.mounted) return;
  unawaited(AppData.i.cerrarSesion());
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute<void>(builder: (_) => const SeleccionAccesoPage()),
        (route) => false,
  );
}

/* ================================================================== */
/* WIDGETS BASE                                                        */
/* ================================================================== */

class Fx extends StatelessWidget {
  final Widget child;
  final int index;
  const Fx({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 350 + index * 120),
      curve: Curves.easeOutCubic,
      builder: (context, v, ch) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, (1 - v) * 22), child: ch),
      ),
      child: child,
    );
  }
}

class NexcoScaffold extends StatelessWidget {
  final List<Widget> children;
  const NexcoScaffold({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [N.bg1, N.bg2],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(children: children),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DashedBorder extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color color;
  final double strokeWidth;
  final Color? fill;
  final EdgeInsets padding;

  const DashedBorder({
    super.key,
    required this.child,
    this.radius = 24,
    this.color = Colors.black87,
    this.strokeWidth = 2,
    this.fill,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedPainter(radius, color, strokeWidth, fill),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _DashedPainter extends CustomPainter {
  final double radius;
  final Color color;
  final double strokeWidth;
  final Color? fill;
  _DashedPainter(this.radius, this.color, this.strokeWidth, this.fill);

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    if (fill != null) {
      canvas.drawShadow(Path()..addRRect(rrect), Colors.black, 4, true);
      canvas.drawRRect(rrect, Paint()..color = fill!);
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        final end = (d + 6) > metric.length ? metric.length : d + 6;
        canvas.drawPath(metric.extractPath(d, end), paint);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedPainter old) =>
      old.radius != radius ||
          old.color != color ||
          old.strokeWidth != strokeWidth ||
          old.fill != fill;
}

class NexcoLogo extends StatelessWidget {
  final double size;
  const NexcoLogo({super.key, this.size = 46});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(40), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/logo.png',
          fit: BoxFit.cover,
          errorBuilder: (context, error, stack) =>
              Icon(Icons.menu_book_rounded, color: N.darkGreen, size: size * 0.6),
        ),
      ),
    );
  }
}

class NexcoHeader extends StatelessWidget {
  final String? subtitle;
  final VoidCallback? onBack;
  const NexcoHeader({super.key, this.subtitle, this.onBack});

  @override
  Widget build(BuildContext context) {
    return DashedBorder(
      radius: 28,
      strokeWidth: 1.4,
      color: Colors.black54,
      fill: N.grey,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: SizedBox(
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    NexcoLogo(),
                    SizedBox(width: 8),
                    Text('NEXCO',
                        style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1,
                            color: N.ink)),
                  ],
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  ),
              ],
            ),
            if (onBack != null)
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_rounded, size: 28),
                  tooltip: 'Regresar',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class GradientButton extends StatelessWidget {
  final String text;
  final List<Color> colors;
  final Color textColor;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;

  const GradientButton({
    super.key,
    required this.text,
    required this.colors,
    required this.onPressed,
    this.textColor = Colors.white,
    this.icon,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final desactivado = onPressed == null && !loading;
    return Opacity(
      opacity: desactivado ? 0.5 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(40),
          onTap: loading ? null : onPressed,
          child: Ink(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(40),
              boxShadow: [
                BoxShadow(
                    color: colors.last.withAlpha(90),
                    blurRadius: 10,
                    offset: const Offset(0, 4)),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (loading)
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: textColor),
                  )
                else ...[
                  if (icon != null) ...[
                    Icon(icon, color: textColor, size: 22),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(text,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: textColor, fontWeight: FontWeight.w800, fontSize: 14)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LinkRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  final VoidCallback onTap;
  const LinkRow({
    super.key,
    required this.icon,
    required this.color,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: color.withAlpha(50), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.black38),
          ],
        ),
      ),
    );
  }
}

class HelpFooter extends StatelessWidget {
  final String forgotText;
  final VoidCallback? onForgot;
  const HelpFooter({
    super.key,
    this.forgotText = '¿Olvidaste tu acceso o PIN?',
    this.onForgot,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Divider(height: 24),
        LinkRow(
          icon: Icons.support_agent_rounded,
          color: const Color(0xFF2B8FB5),
          text: 'Mesa de ayuda / Soporte Técnico',
          onTap: () => abrir(context, const SoportePage()),
        ),
        LinkRow(
          icon: Icons.key_rounded,
          color: N.green,
          text: forgotText,
          onTap: onForgot ?? () => dialogoRecuperar(context),
        ),
      ],
    );
  }
}

class MenuCard extends StatelessWidget {
  final Color bg;
  final Color accent;
  final IconData icon;
  final String title;
  final String desc;
  final String button;
  final int badge;
  final VoidCallback onTap;

  const MenuCard({
    super.key,
    required this.bg,
    required this.accent,
    required this.icon,
    required this.title,
    required this.desc,
    required this.button,
    required this.onTap,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Material(
            color: bg,
            elevation: 4,
            shadowColor: accent.withAlpha(120),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: accent, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Container(
                      width: 74,
                      height: 74,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                              color: accent.withAlpha(90),
                              blurRadius: 10,
                              offset: const Offset(0, 4)),
                        ],
                      ),
                      child: Icon(icon, size: 40, color: accent),
                    ),
                    const SizedBox(height: 10),
                    Text(title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 15.5,
                            height: 1.1,
                            fontWeight: FontWeight.w900,
                            color: N.ink)),
                    const SizedBox(height: 6),
                    Expanded(
                      child: Text(desc,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 12.5, height: 1.2, color: Colors.black87)),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(button,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (badge > 0)
          Positioned(
            top: -8,
            right: -6,
            child: Container(
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              padding: const EdgeInsets.symmetric(horizontal: 7),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.red.shade600,
                shape: BoxShape.rectangle,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text('$badge',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
            ),
          ),
      ],
    );
  }
}

class Panel extends StatelessWidget {
  final String titulo;
  final IconData icono;
  final Color fondo;
  final Color borde;
  final List<Widget> children;
  const Panel({
    super.key,
    required this.titulo,
    required this.icono,
    required this.fondo,
    required this.borde,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borde, width: 1.6),
        boxShadow: [
          BoxShadow(color: borde.withAlpha(50), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, color: borde, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(titulo,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class HeroBanner extends StatelessWidget {
  final String saludo;
  final IconData icono;
  final String titulo;
  final String subtitulo;
  const HeroBanner({
    super.key,
    required this.saludo,
    required this.icono,
    required this.titulo,
    required this.subtitulo,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [N.teal1, N.teal2],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: N.teal1.withAlpha(90), blurRadius: 12, offset: const Offset(0, 5)),
        ],
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(saludo,
                style: const TextStyle(
                    color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          const Text('Plantel Papantla',
              style: TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icono, color: Colors.white, size: 34),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                    Text(subtitulo,
                        style: const TextStyle(color: Colors.white, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class NxField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData? icon;
  final int maxLines;
  final TextCapitalization capitalization;
  final ValueChanged<String>? onChanged;

  const NxField({
    super.key,
    required this.controller,
    required this.hint,
    this.icon,
    this.maxLines = 1,
    this.capitalization = TextCapitalization.none,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      minLines: maxLines,
      onChanged: onChanged,
      textCapitalization: capitalization,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: hint,
        isDense: true,
        prefixIcon: icon == null ? null : Icon(icon, size: 22),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.black26)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: N.teal2, width: 2)),
      ),
    );
  }
}

class NxDropdown<T> extends StatelessWidget {
  final T value;
  final List<T> items;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  const NxDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black26),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          borderRadius: BorderRadius.circular(12),
          items: items
              .map((e) => DropdownMenuItem<T>(
            value: e,
            child: Text(label(e), overflow: TextOverflow.ellipsis),
          ))
              .toList(),
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Tag({super.key, required this.text, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withAlpha(35),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(120)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(text,
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

/* ================================================================== */
/* PANTALLA 1: SELECCIONA TU ACCESO                                    */
/* ================================================================== */

class SeleccionAccesoPage extends StatelessWidget {
  const SeleccionAccesoPage({super.key});

  void _ir(BuildContext context, TipoAcceso tipo) {
    abrir(context, LoginPage(tipo: tipo));
  }

  @override
  Widget build(BuildContext context) {
    return NexcoScaffold(
      children: [
        const Fx(child: NexcoHeader()),
        const SizedBox(height: 26),
        const Fx(
          index: 1,
          child: Text('SELECCIONA TU\nACCESO',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 30,
                  height: 1.15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1,
                  color: N.ink)),
        ),
        const SizedBox(height: 22),
        Fx(
          index: 2,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _TarjetaAcceso(
                    color: N.lightBlue,
                    icono: Icons.assignment_turned_in_rounded,
                    iconoColor: const Color(0xFF7B2D5E),
                    iconoEnCirculo: true,
                    titulo: 'PERSONAL DE\nPREFECTURA',
                    items: const [
                      'Ver datos de tutor',
                      'Reportar incidencias',
                      'Seguimiento escolar',
                    ],
                    boton: GradientButton(
                      text: 'ACCEDER COMO PERFECTO',
                      colors: const [Color(0xFF7B5CF0), Color(0xFF2BC4E0)],
                      onPressed: () => _ir(context, TipoAcceso.prefecto),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    children: [
                      const Icon(Icons.arrow_drop_up_rounded, color: N.gold, size: 26),
                      Expanded(child: Container(width: 3, color: N.gold)),
                      const CircleAvatar(radius: 5, backgroundColor: N.gold),
                    ],
                  ),
                ),
                Expanded(
                  child: _TarjetaAcceso(
                    color: N.lime,
                    icono: Icons.family_restroom_rounded,
                    iconoColor: const Color(0xFFF2A444),
                    titulo: 'TUTORES Y\nPADRES DE\nFAMILIA',
                    items: const [
                      'Monitorear asistencia',
                      'Ver reportes escolares',
                      'Calendario de avisos',
                    ],
                    boton: GradientButton(
                      text: 'ACCEDER COMO TUTOR',
                      textColor: Colors.black,
                      colors: const [Color(0xFFBFFF72), Color(0xFFEAF7DF)],
                      onPressed: () => _ir(context, TipoAcceso.tutor),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Fx(index: 3, child: HelpFooter()),
      ],
    );
  }
}

class _TarjetaAcceso extends StatelessWidget {
  final Color color;
  final Color iconoColor;
  final IconData icono;
  final bool iconoEnCirculo;
  final String titulo;
  final List<String> items;
  final Widget boton;

  const _TarjetaAcceso({
    required this.color,
    required this.icono,
    required this.iconoColor,
    required this.titulo,
    required this.items,
    required this.boton,
    this.iconoEnCirculo = false,
  });

  @override
  Widget build(BuildContext context) {
    final icon = Icon(icono, size: 70, color: iconoColor);
    return DashedBorder(
      fill: color,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      child: Column(
        children: [
          iconoEnCirculo
              ? CircleAvatar(radius: 48, backgroundColor: Colors.white, child: icon)
              : SizedBox(height: 96, child: Center(child: icon)),
          const SizedBox(height: 12),
          Text(titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w900, height: 1.1, color: N.ink)),
          const SizedBox(height: 12),
          ...items.map((e) => Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text('• $e',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
          )),
          const Spacer(),
          const SizedBox(height: 14),
          boton,
        ],
      ),
    );
  }
}

/* ================================================================== */
/* PANTALLA 2: LOGIN (PERFECTO / TUTOR) CON CONTROL DE ACCESO          */
/* ================================================================== */

class LoginPage extends StatefulWidget {
  final TipoAcceso tipo;
  const LoginPage({super.key, required this.tipo});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _ocultar = true;
  bool _cargando = false;

  bool get _esTutor => widget.tipo == TipoAcceso.tutor;

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _ingresar() async {
    FocusScope.of(context).unfocus();
    final user = _userCtrl.text.trim();
    final pass = _passCtrl.text;

    if (user.isEmpty || pass.isEmpty) {
      aviso(
          context,
          _esTutor
              ? 'Ingresa la matrícula y la contraseña'
              : 'Ingresa tu ID de empleado y contraseña',
          error: true);
      return;
    }

    setState(() => _cargando = true);
    final usuario = await AuthService.iniciarSesion(
      id: user,
      password: pass,
      tipo: widget.tipo,
    );
    if (!mounted) return;
    setState(() => _cargando = false);

    if (usuario == null && AuthService.ultimoError.isNotEmpty) {
      aviso(context, AuthService.ultimoError, error: true);
      return;
    }

    if (usuario == null) {
      _passCtrl.clear();
      aviso(context, 'Usuario o contraseña incorrectos (${AuthService.ultimoCodigo}).',
          error: true);
      return;
    }

    TextInput.finishAutofillContext(); // el teléfono ofrece guardar la contraseña
    final Widget destino = _esTutor
        ? TutorHomePage(usuario: usuario)
        : PrefectoHomePage(usuario: usuario);
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute<void>(builder: (_) => destino),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cardColor = _esTutor ? const Color(0xFF7ED957) : const Color(0xFF4B86A8);
    final labelColor = _esTutor ? N.ink : Colors.white;
    final badgeColor = _esTutor ? N.orange : N.darkGreen;
    final fieldIconBg = _esTutor ? const Color(0xFFD9A648) : const Color(0xFFD0D0D4);

    return AutofillGroup(
      child: NexcoScaffold(
        children: [
          Fx(
            child: NexcoHeader(
              subtitle: _esTutor ? 'PLANTEL PAPANTLA' : 'PAPANTLA',
              onBack: () => Navigator.pop(context),
            ),
          ),
          const SizedBox(height: 18),
          Fx(
            index: 1,
            child: Text(_esTutor ? 'INGRESO DE PADRES' : 'INGRESO DE PERFECTO',
                style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                    color: N.ink)),
          ),
          const SizedBox(height: 16),
          Fx(
            index: 2,
            child: DashedBorder(
              fill: cardColor,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _paso(1, _esTutor ? 'Matrícula del Alumno' : 'ID de Empleado', badgeColor,
                      labelColor),
                  const SizedBox(height: 8),
                  _campo(
                    controller: _userCtrl,
                    hint: _esTutor ? 'ej. A22039482' : 'ej. P123456',
                    icon: _esTutor ? Icons.badge_rounded : Icons.person_outline_rounded,
                    iconBg: fieldIconBg,
                    capitalization: TextCapitalization.characters,
                    hints: const [AutofillHints.username],
                  ),
                  const SizedBox(height: 18),
                  _paso(2, _esTutor ? 'Contraseña del Tutor' : 'Contraseña de Acceso',
                      badgeColor, labelColor),
                  const SizedBox(height: 8),
                  _campo(
                    controller: _passCtrl,
                    hint: '• • • • • • • • •',
                    icon: Icons.lock_rounded,
                    iconBg: fieldIconBg,
                    hints: const [AutofillHints.password],
                    obscure: _ocultar,
                    suffix: IconButton(
                      icon: Icon(_ocultar ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                      onPressed: () => setState(() => _ocultar = !_ocultar),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: SizedBox(
                      width: 270,
                      child: GradientButton(
                        text: _esTutor ? 'INGRESAR AL SISTEMA (Padres)' : 'INGRESAR AL SISTEMA',
                        icon: Icons.verified_user_rounded,
                        loading: _cargando,
                        colors: const [Color(0xFFFF3B30), Color(0xFFFF9F2E)],
                        onPressed: _ingresar,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Fx(
            index: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                _esTutor
                    ? 'Para acceder, ingrese la matrícula de su hijo/a y su contraseña de tutor asignada.'
                    : 'Para acceder, ingrese sus credenciales de perfecto.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Fx(index: 4, child: HelpFooter()),
        ],
      ),
    );
  }

  Widget _paso(int n, String texto, Color badge, Color textColor) => Row(
    children: [
      CircleAvatar(
        radius: 17,
        backgroundColor: badge,
        child: Text('$n',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(texto,
            style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.w800)),
      ),
    ],
  );

  Widget _campo({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required Color iconBg,
    bool obscure = false,
    Widget? suffix,
    Iterable<String>? hints,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    return TextField(
      controller: controller,
      autofillHints: hints,
      autocorrect: false,
      enableSuggestions: false,
      obscureText: obscure,
      textCapitalization: capitalization,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
            letterSpacing: 2, fontWeight: FontWeight.w700, color: Colors.black45),
        prefixIcon: Container(
          margin: const EdgeInsets.all(5),
          width: 44,
          decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, size: 26, color: N.ink),
        ),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFF1F1F3),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Colors.black87, width: 1.5)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: N.orange, width: 2.5)),
      ),
    );
  }
}

/* ================================================================== */
/* SOPORTE Y MESA DE AYUDA                                             */
/* ================================================================== */

class SoportePage extends StatelessWidget {
  const SoportePage({super.key});

  static const List<List<String>> _faqs = [
    [
      '¿Olvidaste tu acceso o PIN?',
      'Solicita el restablecimiento a la mesa de ayuda con tu nombre completo y matrícula o ID de empleado.'
    ],
    [
      '¿Cómo reportar una asistencia?',
      'El perfecto entra a "Control de asistencias", elige grupo y fecha, carga la lista y guarda. Los tutores la ven al instante en su calendario.'
    ],
    [
      '¿Cómo recuperar mi contraseña?',
      'Envía un correo a soporte indicando tu usuario. Recibirás una contraseña temporal en un máximo de 24 horas hábiles.'
    ],
  ];

  @override
  Widget build(BuildContext context) {
    return NexcoScaffold(
      children: [
        Fx(
          child: NexcoHeader(
            subtitle: 'Plantel Papantla',
            onBack: () => Navigator.pop(context),
          ),
        ),
        const SizedBox(height: 18),
        const Fx(
          index: 1,
          child: Text('SOPORTE Y MESA\nDE AYUDA',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 28,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: N.ink)),
        ),
        const SizedBox(height: 18),
        Fx(
          index: 2,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFE4F5EC),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFB5DCC6)),
            ),
            child: Column(
              children: [
                const Text('PREGUNTAS FRECUENTES (FAQ)',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                for (final f in _faqs)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.black26),
                    ),
                    child: Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        title: Text(f[0],
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [Text(f[1], style: const TextStyle(fontSize: 14))],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Fx(
          index: 3,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFE2EEFB),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFA9C8E8)),
            ),
            child: Column(
              children: [
                const Text('CANALES DE CONTACTO',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => escribirASoporte(context),
                    child: Ink(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                            colors: [Color(0xFF3D8BFF), Color(0xFF0A4FD6)]),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                              color: N.skyDark.withAlpha(90),
                              blurRadius: 10,
                              offset: const Offset(0, 4)),
                        ],
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.mail_rounded, color: Colors.white, size: 34),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Enviar Correo Electrónico',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800)),
                                SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(N.supportEmail,
                                      style: TextStyle(color: Colors.white, fontSize: 13)),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.send_rounded, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Fx(
          index: 4,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0C9),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE8C46C)),
            ),
            child: const Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.access_time_rounded, size: 24),
                    SizedBox(width: 8),
                    Text('HORARIO DE ATENCIÓN',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  ],
                ),
                SizedBox(height: 4),
                Text('Lunes a Viernes de 8:00 AM a 6:00 PM', style: TextStyle(fontSize: 14)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/* ================================================================== */
/* PERFECTO: DASHBOARD                                                 */
/* ================================================================== */

DateTime hoySinHora() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

List<Widget> _cabeceraPrefecto(
    BuildContext context, Usuario u, IconData icono, String titulo, String sub) {
  return [
    Fx(
      child: NexcoHeader(
        subtitle: 'Plantel Papantla',
        onBack: () => Navigator.pop(context),
      ),
    ),
    const SizedBox(height: 12),
    Fx(
      index: 1,
      child: HeroBanner(
        saludo: 'BIENVENIDO, PERFECTO ${u.nombre.toUpperCase()}',
        icono: icono,
        titulo: titulo,
        subtitulo: sub,
      ),
    ),
    const SizedBox(height: 14),
  ];
}

Widget _pieMiniPrefecto(BuildContext context) {
  return Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Wrap(
      alignment: WrapAlignment.center,
      children: [
        TextButton.icon(
          onPressed: () => dialogoPinAlumno(context),
          icon: const Icon(Icons.key_rounded, size: 18),
          label: const Text('Recuperar PIN de Alumno'),
        ),
        TextButton.icon(
          onPressed: () => abrir(context, const SoportePage()),
          icon: const Icon(Icons.chat_rounded, size: 18),
          label: const Text('Mesa de Ayuda / Soporte'),
        ),
      ],
    ),
  );
}

class PrefectoHomePage extends StatelessWidget {
  final Usuario usuario;
  const PrefectoHomePage({super.key, required this.usuario});

  @override
  Widget build(BuildContext context) {
    final store = AppData.i;
    return NexcoScaffold(
      children: [
        Fx(
          child: NexcoHeader(
            subtitle: 'Plantel Papantla',
            onBack: () => confirmarCerrarSesion(context),
          ),
        ),
        const SizedBox(height: 16),
        Fx(
          index: 1,
          child: Column(
            children: [
              Text('BIENVENIDO, PERFECTO ${usuario.nombre.toUpperCase()}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      color: N.ink)),
              const Text('Plantel Papantla',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              if (usuario.semestres.isNotEmpty)
                Text('Encargado del ${textoSemestres(usuario.semestres)}',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700, color: N.teal2)),

            ],
          ),
        ),
        const SizedBox(height: 18),
        AnimatedBuilder(
          animation: store,
          builder: (context, _) => Column(
            children: [
              SizedBox(
                height: 270,
                child: Row(
                  children: [
                    Expanded(
                      child: MenuCard(
                        bg: N.pink,
                        accent: N.pinkDark,
                        icon: Icons.contact_phone_rounded,
                        title: 'DATOS DEL TUTOR',
                        desc: 'Datos del tutor y persona de contacto',
                        button: 'REGISTRO TUTOR/ACUDIENTE',
                        badge: store.citas.length,
                        onTap: () => abrir(context, DatosTutorPage(usuario: usuario)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MenuCard(
                        bg: N.mint,
                        accent: N.green,
                        icon: Icons.fact_check_rounded,
                        title: 'CONTROL DE ASISTENCIAS',
                        desc: 'Pase de lista y consulta de asistencias y ausencias',
                        button: 'VER LISTA DE DIARIOS',
                        onTap: () => abrir(context, AsistenciaPrefectoPage(usuario: usuario)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 270,
                child: Row(
                  children: [
                    Expanded(
                      child: MenuCard(
                        bg: N.sky,
                        accent: N.skyDark,
                        icon: Icons.gavel_rounded,
                        title: 'REPORTES DISCIPLINARES',
                        desc: 'Reportes disciplinarios y faltas',
                        button: 'REGISTRAR REPORTE',
                        onTap: () => abrir(context, ReportesPrefectoPage(usuario: usuario)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MenuCard(
                        bg: N.sand,
                        accent: N.orange,
                        icon: Icons.campaign_rounded,
                        title: 'AVISOS Y NOTIFICACIONES',
                        desc: 'Crear y enviar avisos generales a los tutores',
                        button: 'REVISA AVISOS Y NOTICIAS',
                        onTap: () => abrir(context, AvisosPrefectoPage(usuario: usuario)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        HelpFooter(
          forgotText: 'Recuperar PIN de Alumno',
          onForgot: () => dialogoPinAlumno(context),
        ),
      ],
    );
  }
}

/* ================================================================== */
/* PERFECTO: DATOS DEL TUTOR (búsqueda)                                */
/* ================================================================== */

class DatosTutorPage extends StatefulWidget {
  final Usuario usuario;
  const DatosTutorPage({super.key, required this.usuario});

  @override
  State<DatosTutorPage> createState() => _DatosTutorPageState();
}

class _DatosTutorPageState extends State<DatosTutorPage> {
  final _nombre = TextEditingController();
  final _matricula = TextEditingController();
  Alumno? _alumno;
  List<Alumno> _candidatos = <Alumno>[];
  bool _buscado = false;

  @override
  void dispose() {
    _nombre.dispose();
    _matricula.dispose();
    super.dispose();
  }

  void _buscar() {
    FocusScope.of(context).unfocus();
    final mat = _matricula.text.trim().toUpperCase();
    final nom = sinAcentos(_nombre.text.trim());
    if (mat.isEmpty && nom.isEmpty) {
      aviso(context, 'Escribe el nombre o la matrícula del alumno', error: true);
      return;
    }
    final store = AppData.i;
    final encontrados = <Alumno>[];
    if (mat.isNotEmpty) {
      final porMat = store.alumno(mat);
      if (porMat != null) encontrados.add(porMat);
    }
    if (encontrados.isEmpty && nom.isNotEmpty) {
      final palabras = nom.split(' ').where((p) => p.isNotEmpty).toList();
      for (final a in store.alumnos) {
        final completo = sinAcentos(a.nombreCompleto);
        if (palabras.every((p) => completo.contains(p))) encontrados.add(a);
      }
    }
    setState(() {
      _alumno = encontrados.length == 1 ? encontrados.first : null;
      _candidatos = encontrados.length > 1 ? encontrados : <Alumno>[];
      _buscado = true;
    });
  }

  Future<void> _copiar(String texto, String que) async {
    await Clipboard.setData(ClipboardData(text: texto));
    if (!mounted) return;
    aviso(context, '$que copiado');
  }

  Widget _dato(IconData icon, String texto, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(icon, size: 18, color: N.pinkDark),
            const SizedBox(width: 8),
            Expanded(
              child: Text(texto,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _noEncontrado() {
    return const Panel(
      titulo: 'SIN RESULTADOS',
      icono: Icons.search_off_rounded,
      fondo: Color(0xFFFFF3E0),
      borde: N.orange,
      children: [
        Text('No se encontró ningún alumno con esos datos. Revisa el nombre o la matrícula (ej. A22039482).'),
      ],
    );
  }

  Widget _panelCandidatos() {
    return Panel(
      titulo: 'VARIOS RESULTADOS (${_candidatos.length})',
      icono: Icons.people_alt_rounded,
      fondo: const Color(0xFFEFF3FF),
      borde: N.skyDark,
      children: [
        const Text('Toca un alumno para ver a su tutor:'),
        const SizedBox(height: 6),
        for (final a in _candidatos.take(15))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              radius: 16,
              backgroundColor: N.sky,
              child: Text(a.nombre[0]),
            ),
            title: Text(a.completo, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${a.matricula} · ${etiquetaGrupo(a.grupo)}'),
            onTap: () => setState(() {
              _alumno = a;
              _candidatos = <Alumno>[];
            }),
          ),
        if (_candidatos.length > 15)
          Text('Y ${_candidatos.length - 15} más. Escribe más datos para afinar.'),
      ],
    );
  }

  Widget _resultado(Alumno a) {
    final t = AppData.i.tutorDe(a);
    if (t == null) return _noEncontrado();
    final hijos = AppData.i.alumnosDeTutor(t.id);
    return Panel(
      titulo: 'TUTOR ENCONTRADO',
      icono: Icons.verified_user_rounded,
      fondo: const Color(0xFFFCE4EC),
      borde: N.pinkDark,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CircleAvatar(
              radius: 34,
              backgroundColor: Colors.white,
              child: Icon(Icons.person_rounded, size: 44, color: N.pinkDark),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${t.apellido} ${t.nombre}'.toUpperCase(),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                  _dato(Icons.phone_rounded, 'TELÉFONO: ${t.telefono}',
                          () => _copiar(t.telefono, 'Teléfono')),
                  _dato(Icons.mail_rounded, 'CORREO: ${t.correo}',
                          () => _copiar(t.correo, 'Correo')),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.circle, size: 14, color: N.green),
                        const SizedBox(width: 8),
                        Text('ESTATUS: ${t.estatus}',
                            style: const TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w800, color: N.darkGreen)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text('ALUMNOS ASOCIADOS',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        for (int i = 0; i < hijos.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.black12),
            ),
            child: Row(
              children: [
                Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(width: 8),
                CircleAvatar(
                  radius: 18,
                  backgroundColor: N.sky,
                  child: Text(hijos[i].nombre[0],
                      style: const TextStyle(fontWeight: FontWeight.w900, color: N.skyDark)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(hijos[i].completo,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('Matrícula: ${hijos[i].matricula} · ${hijos[i].grupo}',
                          style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return NexcoScaffold(
      children: [
        ..._cabeceraPrefecto(context, widget.usuario, Icons.contact_phone_rounded,
            'DATOS DEL TUTOR', 'Búsqueda de tutor y contacto'),
        Fx(
          index: 2,
          child: Panel(
            titulo: 'BÚSQUEDA DE TUTOR',
            icono: Icons.manage_search_rounded,
            fondo: const Color(0xFFE4F5EC),
            borde: N.green,
            children: [
              etiqueta('Nombre del Alumno (Ej. Ana Pérez)'),
              NxField(
                  controller: _nombre,
                  hint: 'Nombre del alumno',
                  icon: Icons.person_rounded,
                  capitalization: TextCapitalization.words),
              etiqueta('Matrícula (Ej. A22039482)'),
              NxField(
                  controller: _matricula,
                  hint: 'A22039482',
                  icon: Icons.badge_rounded,
                  capitalization: TextCapitalization.characters),
              const SizedBox(height: 14),
              GradientButton(
                text: 'BUSCAR',
                icon: Icons.search_rounded,
                colors: const [Color(0xFF2EAD5B), Color(0xFF167A3C)],
                onPressed: _buscar,
              ),
            ],
          ),
        ),
        if (_buscado && _candidatos.isNotEmpty) _panelCandidatos(),
        if (_buscado && _candidatos.isEmpty)
          (_alumno == null ? _noEncontrado() : _resultado(_alumno!)),
        AnimatedBuilder(
          animation: AppData.i,
          builder: (context, _) {
            final citas = AppData.i.citas.reversed.toList();
            return Panel(
              titulo: 'SOLICITUDES DE CITA (${citas.length})',
              icono: Icons.event_available_rounded,
              fondo: const Color(0xFFEFF3FF),
              borde: N.skyDark,
              children: [
                if (citas.isEmpty)
                  const Text('Sin solicitudes. Los tutores las envían desde "Seguimiento disciplinario".'),
                for (final c in citas) _citaTile(c),
              ],
            );
          },
        ),
        _pieMiniPrefecto(context),
      ],
    );
  }

  Widget _citaTile(Cita c) {
    final a = AppData.i.alumno(c.matricula);
    final t = a == null ? null : AppData.i.tutorDe(a);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Row(
        children: [
          const Icon(Icons.event_rounded, color: N.skyDark),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${t == null ? 'Tutor' : 'Tutor ${t.apellido}'} · ${a?.corto ?? c.matricula}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${fmtFecha(c.fecha)} · ${c.motivo}',
                    style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/* ================================================================== */
/* PERFECTO: REGISTRO DE ASISTENCIAS                                   */
/* ================================================================== */

class AsistenciaPrefectoPage extends StatefulWidget {
  final Usuario usuario;
  const AsistenciaPrefectoPage({super.key, required this.usuario});

  @override
  State<AsistenciaPrefectoPage> createState() => _AsistenciaPrefectoPageState();
}

class _AsistenciaPrefectoPageState extends State<AsistenciaPrefectoPage> {
  String _grupo = primerGrupo();
  DateTime _fecha = hoySinHora();
  bool _cargada = false;
  bool _cargandoLista = false;
  List<Alumno> _lista = [];
  final Map<String, EstadoAsistencia> _estados = {};

  Future<void> _elegirFecha() async {
    final hoy = hoySinHora();
    final r = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(hoy.year - 1, hoy.month, hoy.day),
      lastDate: hoy,
    );
    if (!mounted || r == null) return;
    setState(() {
      _fecha = DateTime(r.year, r.month, r.day);
      _cargada = false;
    });
  }

  Future<void> _cargar() async {
    setState(() => _cargandoLista = true);
    await AppData.i.cargarDia(_fecha);
    if (!mounted) return;
    final lista = AppData.i.alumnosDeGrupo(_grupo);
    setState(() {
      _lista = lista;
      _estados.clear();
      for (final a in lista) {
        _estados[a.matricula] =
            AppData.i.registro(a.matricula, _fecha)?.estado ?? EstadoAsistencia.asistio;
      }
      _cargada = true;
      _cargandoLista = false;
    });
  }

  void _guardar() {
    AppData.i.guardarAsistencia(_fecha, Map<String, EstadoAsistencia>.from(_estados));
    final faltas = _estados.values.where((e) => e == EstadoAsistencia.falta).length;
    aviso(context, 'Asistencia guardada: ${_lista.length - faltas} asistieron, $faltas faltas');
  }

  Widget _fila(Alumno a) {
    final est = _estados[a.matricula] ?? EstadoAsistencia.asistio;
    final reg = AppData.i.registro(a.matricula, _fecha);
    final falta = est == EstadoAsistencia.falta;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.black12)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: falta ? const Color(0xFFFFD6D6) : N.mint,
            child: Text(a.nombre[0],
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.corto,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                if (est == EstadoAsistencia.retardo)
                  const Tag(text: 'Retardo', color: Color(0xFFB58900)),
                if (falta && reg != null && reg.justificada)
                  const Tag(text: 'Justificada por el tutor', color: N.green),
              ],
            ),
          ),
          Switch(
            value: !falta,
            onChanged: (v) => setState(() {
              _estados[a.matricula] =
              v ? EstadoAsistencia.asistio : EstadoAsistencia.falta;
            }),
          ),
          IconButton(
            icon: Icon(Icons.close_rounded, color: falta ? Colors.red.shade700 : Colors.black26),
            onPressed: () =>
                setState(() => _estados[a.matricula] = EstadoAsistencia.falta),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AppData.i.misGrupos.isEmpty) {
      return sinAlumnosPage(
          context, widget.usuario, Icons.event_note_rounded, 'REGISTRO DE ASISTENCIAS');
    }
    return NexcoScaffold(
      children: [
        ..._cabeceraPrefecto(context, widget.usuario, Icons.event_note_rounded,
            'REGISTRO DE ASISTENCIAS', 'Control escolar y pase de lista diario'),
        Fx(
          index: 2,
          child: Panel(
            titulo: 'REGISTRO DE ASISTENCIAS',
            icono: Icons.schedule_rounded,
            fondo: const Color(0xFFE8F6F3),
            borde: N.teal2,
            children: [
              etiqueta('Grupo o Grado (Ej. 301-INFO):'),
              NxDropdown<String>(
                value: _grupo,
                items: AppData.i.misGrupos,
                label: etiquetaGrupo,
                onChanged: (v) => setState(() {
                  _grupo = v;
                  _cargada = false;
                }),
              ),
              etiqueta('Fecha:'),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _elegirFecha,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.black26),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_month_rounded, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(fmtFecha(_fecha),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                      const Icon(Icons.arrow_drop_down_rounded),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              GradientButton(
                text: 'CARGAR LISTA',
                icon: Icons.search_rounded,
                colors: const [N.teal1, N.teal2],
                loading: _cargandoLista,
                onPressed: _cargar,
              ),
            ],
          ),
        ),
        if (_cargada)
          Panel(
            titulo:
            'LISTA DE ASISTENCIA - ${_fecha.day} ${_mesesCorto[_fecha.month - 1].toUpperCase()}',
            icono: Icons.groups_rounded,
            fondo: const Color(0xFFF3FBF5),
            borde: N.green,
            children: [
              const Row(
                children: [
                  Expanded(
                      child: Text('Alumno(a)',
                          style: TextStyle(fontWeight: FontWeight.w900))),
                  Text('Asistió | Falta', style: TextStyle(fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 4),
              for (final a in _lista) _fila(a),
              const SizedBox(height: 14),
              GradientButton(
                text: 'GUARDAR ASISTENCIA',
                icon: Icons.save_rounded,
                colors: const [Color(0xFF2EAD5B), Color(0xFF167A3C)],
                onPressed: _guardar,
              ),
            ],
          ),
        _pieMiniPrefecto(context),
      ],
    );
  }
}

/* ================================================================== */
/* PERFECTO: REPORTES DISCIPLINARIOS                                   */
/* ================================================================== */

class ReportesPrefectoPage extends StatefulWidget {
  final Usuario usuario;
  const ReportesPrefectoPage({super.key, required this.usuario});

  @override
  State<ReportesPrefectoPage> createState() => _ReportesPrefectoPageState();
}

class _ReportesPrefectoPageState extends State<ReportesPrefectoPage> {
  static const List<String> _faltas = [
    'Indisciplina / Conducta inapropiada',
    'Uso indebido de celular',
    'Retardo al ingresar al aula',
    'Falta de uniforme',
    'Agresión verbal o física',
    'Daño a instalaciones',
  ];
  static const List<String> _graves = ['Agresión verbal o física', 'Daño a instalaciones'];

  String _grupo = primerGrupo();
  String _matricula = primerAlumno(primerGrupo());
  String _falta = _faltas.first;
  TipoDoc _tipoDoc = TipoDoc.amonestacion;
  final _desc = TextEditingController();
  final _sancion = TextEditingController(text: 'Aviso al tutor y reporte en expediente');

  @override
  void dispose() {
    _desc.dispose();
    _sancion.dispose();
    super.dispose();
  }

  void _enviar() {
    FocusScope.of(context).unfocus();
    final desc = _desc.text.trim();
    final sancion = _sancion.text.trim();
    if (desc.isEmpty || sancion.isEmpty) {
      aviso(context, 'Describe los hechos y la sanción aplicada', error: true);
      return;
    }
    final a = AppData.i.alumno(_matricula);
    if (a == null) return;
    AppData.i.agregarReporte(
      matricula: _matricula,
      titulo: _falta,
      tipo: _tipoDoc,
      grave: _graves.contains(_falta),
      descripcion: desc,
      sancion: sancion,
      autor: 'Perfecto ${widget.usuario.nombre}',
    );
    _desc.clear();
    aviso(context, 'Reporte enviado al tutor de ${a.corto}');
  }

  Widget _filaReporte(Reporte r) {
    final a = AppData.i.alumno(r.matricula);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a?.corto ?? r.matricula,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(r.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          r.firmado
              ? const Tag(text: 'Firmado', color: N.green, icon: Icons.check_circle_rounded)
              : const Tag(text: 'Pendiente', color: N.orange, icon: Icons.schedule_rounded),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AppData.i.misGrupos.isEmpty) {
      return sinAlumnosPage(
          context, widget.usuario, Icons.assignment_rounded, 'REPORTES DISCIPLINARIOS');
    }
    final alumnosGrupo = AppData.i.alumnosDeGrupo(_grupo);
    return NexcoScaffold(
      children: [
        ..._cabeceraPrefecto(context, widget.usuario, Icons.assignment_rounded,
            'REPORTES DISCIPLINARIOS', 'Crear y registrar reporte de conducta'),
        Fx(
          index: 2,
          child: Panel(
            titulo: 'DATOS DEL ALUMNO',
            icono: Icons.school_rounded,
            fondo: const Color(0xFFE8F6F3),
            borde: N.teal2,
            children: [
              etiqueta('Grupo o Grado:'),
              NxDropdown<String>(
                value: _grupo,
                items: AppData.i.misGrupos,
                label: etiquetaGrupo,
                onChanged: (v) => setState(() {
                  _grupo = v;
                  _matricula = AppData.i.alumnosDeGrupo(v).first.matricula;
                }),
              ),
              etiqueta('Alumno(a):'),
              NxDropdown<String>(
                value: _matricula,
                items: alumnosGrupo.map((a) => a.matricula).toList(),
                label: (m) => AppData.i.alumno(m)?.corto ?? m,
                onChanged: (v) => setState(() => _matricula = v),
              ),
            ],
          ),
        ),
        Panel(
          titulo: 'DETALLES DE LA FALTA',
          icono: Icons.warning_amber_rounded,
          fondo: const Color(0xFFFDEBEC),
          borde: N.red,
          children: [
            etiqueta('Tipo de Falta:'),
            NxDropdown<String>(
              value: _falta,
              items: _faltas,
              label: (e) => e,
              onChanged: (v) => setState(() => _falta = v),
            ),
            etiqueta('Descripción de los Hechos:'),
            NxField(controller: _desc, hint: 'Describe lo ocurrido...', maxLines: 4),
          ],
        ),
        Panel(
          titulo: 'SANCIÓN Y MEDIDA APLICADA',
          icono: Icons.gavel_rounded,
          fondo: const Color(0xFFFFF4DC),
          borde: N.orange,
          children: [
            etiqueta('Tipo de documento:'),
            NxDropdown<TipoDoc>(
              value: _tipoDoc,
              items: TipoDoc.values,
              label: (e) => e.etiqueta,
              onChanged: (v) => setState(() => _tipoDoc = v),
            ),
            etiqueta('Sanción / Medida:'),
            NxField(controller: _sancion, hint: 'Medida aplicada'),
          ],
        ),
        GradientButton(
          text: 'ENVIAR REPORTE',
          icon: Icons.emergency_share_rounded,
          colors: const [Color(0xFFD62839), Color(0xFFB01E3D)],
          onPressed: _enviar,
        ),
        const SizedBox(height: 16),
        AnimatedBuilder(
          animation: AppData.i,
          builder: (context, _) {
            final ult = AppData.i.reportes.reversed.take(4).toList();
            return Panel(
              titulo: 'REPORTES ENVIADOS',
              icono: Icons.history_rounded,
              fondo: const Color(0xFFF1F4F9),
              borde: Colors.blueGrey,
              children: [
                if (ult.isEmpty) const Text('Aún no hay reportes.'),
                for (final r in ult) _filaReporte(r),
              ],
            );
          },
        ),
        _pieMiniPrefecto(context),
      ],
    );
  }
}

/* ================================================================== */
/* PERFECTO: AVISOS Y NOTIFICACIONES                                   */
/* ================================================================== */

class AvisosPrefectoPage extends StatefulWidget {
  final Usuario usuario;
  const AvisosPrefectoPage({super.key, required this.usuario});

  @override
  State<AvisosPrefectoPage> createState() => _AvisosPrefectoPageState();
}

class _AvisosPrefectoPageState extends State<AvisosPrefectoPage> {
  static const List<String> _destinos = [AppData.destTodos, AppData.destPendientes];
  List<String> get _grupos => ['Todos los grupos', ...AppData.i.misGrupos];

  String _dest = AppData.destTodos;
  String _grupo = 'Todos los grupos';
  final _titulo = TextEditingController();
  final _cuerpo = TextEditingController();
  bool _urgente = false;
  bool _confirmacion = false;
  DateTime _fecha = hoySinHora();

  @override
  void dispose() {
    _titulo.dispose();
    _cuerpo.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final hoy = hoySinHora();
    final r = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: hoy,
      lastDate: DateTime(hoy.year + 1, hoy.month, hoy.day),
    );
    if (!mounted || r == null) return;
    setState(() => _fecha = DateTime(r.year, r.month, r.day));
  }

  void _enviar() {
    FocusScope.of(context).unfocus();
    final t = _titulo.text.trim();
    final c = _cuerpo.text.trim();
    if (t.isEmpty || c.isEmpty) {
      aviso(context, 'Escribe el título y el mensaje del aviso', error: true);
      return;
    }
    final m = AppData.i.enviarAviso(
      titulo: t,
      cuerpo: c,
      destino: _dest,
      grupo: _grupo,
      urgente: _urgente,
      confirmacion: _confirmacion,
      fecha: _fecha,
      autor: 'Prefectura',
    );
    if (m == null) {
      aviso(context, 'No hay tutores que cumplan con ese filtro', error: true);
      return;
    }
    _titulo.clear();
    _cuerpo.clear();
    setState(() {
      _urgente = false;
      _confirmacion = false;
      _fecha = hoySinHora();
    });
    aviso(context, 'Aviso enviado a ${m.destinos.length} tutor(es)');
  }

  Widget _check(String texto, bool valor, ValueChanged<bool> cambio) {
    return CheckboxListTile(
      value: valor,
      onChanged: (v) => cambio(v ?? false),
      title: Text(texto, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      dense: true,
    );
  }

  Widget _filaEnviado(Mensaje m) {
    final futuro = m.fecha.isAfter(DateTime.now()) && !mismoDia(m.fecha, DateTime.now());
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(m.titulo,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Tag(
                  text: 'Leído: ${m.leidos.length}/${m.destinos.length}',
                  color: N.skyDark,
                  icon: Icons.mark_email_read_rounded),
              if (m.requiereConfirmacion)
                Tag(
                    text: 'Confirmado: ${m.confirmados.length}',
                    color: N.green,
                    icon: Icons.check_circle_rounded),
              if (m.categoria == CategoriaMsg.urgente)
                const Tag(text: 'Urgente', color: N.red, icon: Icons.warning_amber_rounded),
              if (futuro)
                Tag(
                    text: 'Programado ${fmtFecha(m.fecha)}',
                    color: N.orange,
                    icon: Icons.schedule_rounded),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esHoy = mismoDia(_fecha, DateTime.now());
    return NexcoScaffold(
      children: [
        ..._cabeceraPrefecto(context, widget.usuario, Icons.campaign_rounded,
            'AVISOS Y NOTIFICACIONES', 'Crear y enviar comunicado oficial'),
        Fx(
          index: 2,
          child: Panel(
            titulo: 'DESTINATARIOS',
            icono: Icons.groups_rounded,
            fondo: const Color(0xFFE8F6F3),
            borde: N.teal2,
            children: [
              etiqueta('Enviar a:'),
              NxDropdown<String>(
                value: _dest,
                items: _destinos,
                label: (e) => e,
                onChanged: (v) => setState(() => _dest = v),
              ),
              etiqueta('Grupo / Grado (Filtro):'),
              NxDropdown<String>(
                value: _grupo,
                items: _grupos,
                label: etiquetaGrupo,
                onChanged: (v) => setState(() => _grupo = v),
              ),
            ],
          ),
        ),
        Panel(
          titulo: 'REDACCIÓN DEL MENSAJE',
          icono: Icons.chat_rounded,
          fondo: const Color(0xFFFFF4DC),
          borde: N.orange,
          children: [
            etiqueta('Título del Aviso:'),
            NxField(controller: _titulo, hint: 'Ej. Reunión de Padres de Familia'),
            etiqueta('Mensaje / Cuerpo del aviso:'),
            NxField(controller: _cuerpo, hint: 'Escribe el comunicado...', maxLines: 4),
          ],
        ),
        Panel(
          titulo: 'CONFIGURACIÓN DE ENVÍO',
          icono: Icons.settings_rounded,
          fondo: const Color(0xFFFFEFD9),
          borde: N.gold,
          children: [
            _check('Marcar como urgente (Notificación prioritaria)', _urgente,
                    (v) => setState(() => _urgente = v)),
            _check('Solicitar confirmación de lectura', _confirmacion,
                    (v) => setState(() => _confirmacion = v)),
            etiqueta('Fecha de publicación:'),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _elegirFecha,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.black26),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_month_rounded, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                          '${esHoy ? 'Inmediato' : 'Programado'} (${fmtFecha(_fecha)})',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                    const Icon(Icons.arrow_drop_down_rounded),
                  ],
                ),
              ),
            ),
          ],
        ),
        GradientButton(
          text: 'ENVIAR NOTIFICACIÓN',
          icon: Icons.notifications_active_rounded,
          colors: const [Color(0xFFF5A300), Color(0xFFF07F00)],
          onPressed: _enviar,
        ),
        const SizedBox(height: 16),
        AnimatedBuilder(
          animation: AppData.i,
          builder: (context, _) {
            final lista = AppData.i.mensajes.reversed.take(4).toList();
            return Panel(
              titulo: 'AVISOS ENVIADOS',
              icono: Icons.outbox_rounded,
              fondo: const Color(0xFFF1F4F9),
              borde: Colors.blueGrey,
              children: [
                for (final m in lista) _filaEnviado(m),
              ],
            );
          },
        ),
        _pieMiniPrefecto(context),
      ],
    );
  }
}

/* ================================================================== */
/* TUTOR: UTILIDADES                                                   */
/* ================================================================== */

Alumno alumnoDe(Usuario u) =>
    AppData.i.alumno(u.id) ??
        Alumno(
          matricula: u.id,
          nombre: '',
          apellido1: '',
          apellido2: '',
          grupo: '',
          tutorId: '',
        );

Color colorEstado(RegistroAsistencia r) {
  if (r.estado == EstadoAsistencia.asistio) return N.green;
  if (r.justificada) return const Color(0xFFB7794A);
  if (r.estado == EstadoAsistencia.falta) return Colors.red.shade600;
  return const Color(0xFFE0B000);
}

List<Widget> _cabeceraTutor(BuildContext context, Usuario u, IconData icono, Color color,
    String titulo, String linea) {
  return [
    Fx(
      child: NexcoHeader(
        subtitle: 'Plantel Papantla',
        onBack: () => Navigator.pop(context),
      ),
    ),
    const SizedBox(height: 14),
    Fx(
      index: 1,
      child: Column(
        children: [
          const Text('PORTAL DEL TUTOR',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icono, color: color, size: 30),
              const SizedBox(width: 8),
              Flexible(
                child: Text(titulo,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(linea,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: Colors.black87)),
        ],
      ),
    ),
    const SizedBox(height: 14),
  ];
}

class MotivoDialog extends StatefulWidget {
  const MotivoDialog({super.key});
  @override
  State<MotivoDialog> createState() => _MotivoDialogState();
}

class _MotivoDialogState extends State<MotivoDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Justificar'),
      content: TextField(
        controller: _c,
        maxLines: 3,
        decoration: const InputDecoration(
          hintText: 'Motivo (ej. cita médica)',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(context, _c.text),
          child: const Text('Enviar'),
        ),
      ],
    );
  }
}

void abrirJustificantes(BuildContext context, Alumno alumno) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => AnimatedBuilder(
      animation: AppData.i,
      builder: (ctx2, _) {
        final lista = AppData.i.incidencias(alumno.matricula).take(20).toList();
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx2).size.height * 0.75),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 18, 16, 8),
                  child: Text('JUSTIFICANTES',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Justifica faltas o retardos. Prefectura lo verá en su lista.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13)),
                ),
                const SizedBox(height: 8),
                if (lista.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(30),
                    child: Text('Sin faltas ni retardos. ¡Excelente!'),
                  )
                else
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final e in lista)
                          ListTile(
                            leading: Icon(
                              e.value.estado == EstadoAsistencia.falta
                                  ? Icons.cancel_rounded
                                  : Icons.watch_later_rounded,
                              color: colorEstado(e.value),
                            ),
                            title: Text(
                                '${fmtCorta(e.key)} - ${e.value.estado == EstadoAsistencia.falta ? 'Falta' : 'Retardo'}',
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(e.value.justificada
                                ? 'Justificada: ${e.value.motivo}'
                                : 'Sin justificar'),
                            trailing: e.value.justificada
                                ? const Icon(Icons.verified_rounded, color: N.green)
                                : TextButton(
                              onPressed: () async {
                                final motivo = await showDialog<String>(
                                  context: ctx2,
                                  builder: (_) => const MotivoDialog(),
                                );
                                if (motivo != null && motivo.trim().isNotEmpty) {
                                  AppData.i.justificar(
                                      alumno.matricula, e.key, motivo.trim());
                                }
                              },
                              child: const Text('Justificar'),
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/* ================================================================== */
/* TUTOR: DASHBOARD                                                    */
/* ================================================================== */

class TutorHomePage extends StatelessWidget {
  final Usuario usuario;
  const TutorHomePage({super.key, required this.usuario});

  @override
  Widget build(BuildContext context) {
    final store = AppData.i;
    final alumno = alumnoDe(usuario);
    return NexcoScaffold(
      children: [
        Fx(
          child: NexcoHeader(
            subtitle: 'Plantel Papantla',
            onBack: () => confirmarCerrarSesion(context),
          ),
        ),
        const SizedBox(height: 16),
        Fx(
          index: 1,
          child: Column(
            children: [
              Text('BIENVENIDO, TUTOR ${usuario.nombre.toUpperCase()}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      color: N.ink)),
              const Text('Plantel Papantla',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
              Text('Alumno(a): ${alumno.nombreCompleto} · ${etiquetaGrupo(alumno.grupo)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: Colors.black54)),
              const SizedBox(height: 14),
              const Text('PORTAL DEL TUTOR',
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: N.ink)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AnimatedBuilder(
          animation: store,
          builder: (context, _) => Column(
            children: [
              SizedBox(
                height: 270,
                child: Row(
                  children: [
                    Expanded(
                      child: MenuCard(
                        bg: N.mint,
                        accent: N.green,
                        icon: Icons.event_available_rounded,
                        title: 'CONTROL DE ASISTENCIAS',
                        desc: 'Monitorear asistencias y control escolar',
                        button: 'VER HISTORIAL DIARIO',
                        onTap: () => abrir(context, TutorAsistenciasPage(usuario: usuario)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MenuCard(
                        bg: N.pink,
                        accent: N.pinkDark,
                        icon: Icons.gavel_rounded,
                        title: 'SEGUIMIENTO DISCIPLINARIO',
                        desc: 'Reportes de conducta, asistencia y avisos',
                        button: 'VER REPORTES Y AVISOS',
                        badge: store.pendientesFirma(alumno.matricula),
                        onTap: () => abrir(context, TutorSeguimientoPage(usuario: usuario)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 250,
                child: MenuCard(
                  bg: N.sand,
                  accent: N.orange,
                  icon: Icons.notifications_active_rounded,
                  title: 'MENSAJES RECIBIDOS',
                  desc:
                  'Consulta todos los mensajes y avisos oficiales que te han enviado del plantel',
                  button: 'VER MENSAJES RECIBIDOS',
                  badge: store.noLeidos(alumno.matricula),
                  onTap: () => abrir(context, TutorMensajesPage(usuario: usuario)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        HelpFooter(
          forgotText: '¿Olvidaste tu contraseña o PIN de Tutor?',
          onForgot: () => dialogoPinTutor(context, alumno),
        ),
      ],
    );
  }
}

/* ================================================================== */
/* TUTOR: CONTROL DE ASISTENCIAS                                       */
/* ================================================================== */

class _CalendarioMes extends StatelessWidget {
  final DateTime mes;
  final String matricula;
  final void Function(DateTime, RegistroAsistencia) onDia;
  const _CalendarioMes({required this.mes, required this.matricula, required this.onDia});

  Widget _celda(int n, int dias) {
    if (n < 1 || n > dias) {
      return Container(
        height: 46,
        decoration: BoxDecoration(border: Border.all(color: Colors.black12)),
      );
    }
    final fecha = DateTime(mes.year, mes.month, n);
    final reg = AppData.i.registro(matricula, fecha);
    final esHoy = mismoDia(fecha, DateTime.now());
    return InkWell(
      onTap: reg == null ? null : () => onDia(fecha, reg),
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: esHoy ? const Color(0xFFFFF4C7) : Colors.white,
          border: Border.all(color: esHoy ? N.orange : Colors.black12, width: esHoy ? 2 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$n', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: reg == null ? Colors.transparent : colorEstado(reg),
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primero = DateTime(mes.year, mes.month, 1);
    final dias = DateTime(mes.year, mes.month + 1, 0).day;
    final offset = primero.weekday - 1;
    final filas = ((offset + dias) / 7).ceil();
    const nombres = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return Column(
      children: [
        Row(
          children: [
            for (final d in nombres)
              Expanded(
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  color: const Color(0xFFE2C58A),
                  child: Text(d, style: const TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
          ],
        ),
        for (int f = 0; f < filas; f++)
          Row(
            children: [
              for (int c = 0; c < 7; c++) Expanded(child: _celda(f * 7 + c - offset + 1, dias)),
            ],
          ),
      ],
    );
  }
}

class TutorAsistenciasPage extends StatefulWidget {
  final Usuario usuario;
  const TutorAsistenciasPage({super.key, required this.usuario});

  @override
  State<TutorAsistenciasPage> createState() => _TutorAsistenciasPageState();
}

class _TutorAsistenciasPageState extends State<TutorAsistenciasPage> {
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);

  void _detalleDia(DateTime d, RegistroAsistencia r) {
    String estado = 'Retardo';
    if (r.estado == EstadoAsistencia.asistio) estado = 'Asistió';
    if (r.estado == EstadoAsistencia.falta) estado = 'Falta';
    final extra = r.justificada ? '\nJustificada: ${r.motivo}' : '';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(fmtCorta(d)),
        content: Text('$estado$extra', style: const TextStyle(fontSize: 16)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
        ],
      ),
    );
  }

  Widget _punto(Color c, String t) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 11, height: 11, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
      const SizedBox(width: 5),
      Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final a = alumnoDe(widget.usuario);
    final ahora = DateTime.now();
    final esMesActual = _mes.year > ahora.year ||
        (_mes.year == ahora.year && _mes.month >= ahora.month);

    return NexcoScaffold(
      children: [
        Fx(
          child: NexcoHeader(
            subtitle: 'Plantel Papantla',
            onBack: () => Navigator.pop(context),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFE2C58A),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text('BIENVENIDO, TUTOR ${widget.usuario.nombre.toUpperCase()} - Plantel Papantla',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 12),
        const Text('PORTAL DEL TUTOR',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
        const SizedBox(height: 12),
        AnimatedBuilder(
          animation: AppData.i,
          builder: (context, _) {
            final c = AppData.i.conteo(a.matricula);
            final total = c[0] + c[1] + c[2];
            final pct = total == 0 ? 100 : ((c[0] + c[2]) * 100 / total).round();
            final inc = AppData.i.incidencias(a.matricula).take(3).toList();
            return Column(
              children: [
                // Resumen del alumno
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFFDFF5E6), Color(0xFFBFE6CE)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF8CC7A0), width: 1.5),
                  ),
                  child: Column(
                    children: [
                      const Text('CONTROL DE ASISTENCIAS',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const CircleAvatar(
                            radius: 34,
                            backgroundColor: Colors.white,
                            child: Icon(Icons.face_3_rounded, size: 44, color: N.darkGreen),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a.completo,
                                    style: const TextStyle(
                                        fontSize: 17, fontWeight: FontWeight.w900)),
                                Text('(${a.matricula})',
                                    style: const TextStyle(fontSize: 14)),
                              ],
                            ),
                          ),
                          Container(width: 1.5, height: 52, color: Colors.black26),
                          const SizedBox(width: 12),
                          Column(
                            children: [
                              Text('$pct%',
                                  style: const TextStyle(
                                      fontSize: 30, fontWeight: FontWeight.w900)),
                              const Text('Asistencia', style: TextStyle(fontSize: 13)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text.rich(
                        TextSpan(
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                          children: [
                            const TextSpan(text: 'Asistencias: '),
                            TextSpan(text: '${c[0]}', style: const TextStyle(color: N.green)),
                            const TextSpan(text: ' | Faltas: '),
                            TextSpan(
                                text: '${c[1]}',
                                style: TextStyle(color: Colors.red.shade700)),
                            const TextSpan(text: ' | Retardos: '),
                            TextSpan(
                                text: '${c[2]}',
                                style: const TextStyle(color: Color(0xFFB58900))),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                // Calendario
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F1EE),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFA9C9BE), width: 1.5),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left_rounded, size: 30),
                            onPressed: () => setState(
                                    () => _mes = DateTime(_mes.year, _mes.month - 1)),
                          ),
                          Text('${_meses[_mes.month - 1]} ${_mes.year}',
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w900)),
                          IconButton(
                            icon: const Icon(Icons.chevron_right_rounded, size: 30),
                            onPressed: esMesActual
                                ? null
                                : () => setState(
                                    () => _mes = DateTime(_mes.year, _mes.month + 1)),
                          ),
                        ],
                      ),
                      _CalendarioMes(mes: _mes, matricula: a.matricula, onDia: _detalleDia),
                      const SizedBox(height: 10),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          _punto(N.green, 'Asistencias: ${c[0]}'),
                          _punto(Colors.red.shade600, 'Faltas: ${c[1]}'),
                          _punto(const Color(0xFFE0B000), 'Retardos: ${c[2]}'),
                          _punto(const Color(0xFFB7794A), 'Justificadas'),
                        ],
                      ),
                    ],
                  ),
                ),
                // Incidencias recientes
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFFE0BB63), Color(0xFFB98B2E)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (inc.isEmpty)
                        const Text('• Sin faltas ni retardos recientes',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      for (final e in inc)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                              '• ${_dos(e.key.day)} ${_mesesCorto[e.key.month - 1]} - ${e.value.estado == EstadoAsistencia.retardo ? 'Retardo en clase' : (e.value.justificada ? 'Falta justificada' : 'Falta injustificada')}',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => abrirJustificantes(context, a),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: N.ink,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(Icons.description_rounded),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('VER JUSTIFICANTES / JUSTIFICAR FALTA',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              onPressed: () => dialogoPinTutor(context, a),
              icon: const Icon(Icons.key_rounded, size: 18),
              label: const Text('Recuperar PIN'),
            ),
            TextButton.icon(
              onPressed: () => abrir(context, const SoportePage()),
              icon: const Icon(Icons.chat_rounded, size: 18),
              label: const Text('Ver Ayuda y Soporte'),
            ),
          ],
        ),
      ],
    );
  }
}

/* ================================================================== */
/* TUTOR: SEGUIMIENTO DISCIPLINARIO                                    */
/* ================================================================== */

class DetalleReporteDialog extends StatefulWidget {
  final Reporte reporte;
  const DetalleReporteDialog({super.key, required this.reporte});

  @override
  State<DetalleReporteDialog> createState() => _DetalleReporteDialogState();
}

class _DetalleReporteDialogState extends State<DetalleReporteDialog> {
  bool _enterado = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.reporte;
    return AlertDialog(
      title: Text(r.tipo.etiqueta),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r.titulo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Fecha: ${fmtFecha(r.fecha)} · ${fmtHora(r.fecha)}'),
            Text('Registró: ${r.autor}'),
            const SizedBox(height: 10),
            Text(r.descripcion),
            const SizedBox(height: 10),
            Text('Medida aplicada: ${r.sancion}',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            if (!r.firmado)
              CheckboxListTile(
                value: _enterado,
                onChanged: (v) => setState(() => _enterado = v ?? false),
                title: const Text('Estoy enterado(a) y firmo de conformidad',
                    style: TextStyle(fontSize: 14)),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        if (!r.firmado)
          FilledButton(
            onPressed: _enterado
                ? () {
              AppData.i.firmarReporte(r);
              Navigator.pop(context);
            }
                : null,
            child: const Text('Firmar'),
          ),
      ],
    );
  }
}

class CitaDialog extends StatefulWidget {
  final Alumno alumno;
  const CitaDialog({super.key, required this.alumno});

  @override
  State<CitaDialog> createState() => _CitaDialogState();
}

class _CitaDialogState extends State<CitaDialog> {
  static const List<String> _motivos = [
    'Seguimiento de conducta',
    'Asistencias y retardos',
    'Rendimiento académico',
    'Otro asunto',
  ];
  String _motivo = _motivos.first;
  DateTime _fecha = _manana();

  static DateTime _manana() {
    final h = hoySinHora();
    return DateTime(h.year, h.month, h.day + 1);
  }

  Future<void> _elegir() async {
    final m = _manana();
    final r = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: m,
      lastDate: DateTime(m.year, m.month, m.day + 90),
    );
    if (!mounted || r == null) return;
    setState(() => _fecha = DateTime(r.year, r.month, r.day));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Solicitar cita'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Orientación / Tutoría para ${widget.alumno.nombreCompleto}'),
          const SizedBox(height: 12),
          NxDropdown<String>(
            value: _motivo,
            items: _motivos,
            label: (e) => e,
            onChanged: (v) => setState(() => _motivo = v),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _elegir,
            icon: const Icon(Icons.calendar_month_rounded),
            label: Text('Fecha preferida: ${fmtFecha(_fecha)}'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            Cita(matricula: widget.alumno.matricula, fecha: _fecha, motivo: _motivo),
          ),
          child: const Text('Enviar solicitud'),
        ),
      ],
    );
  }
}

class TutorSeguimientoPage extends StatefulWidget {
  final Usuario usuario;
  const TutorSeguimientoPage({super.key, required this.usuario});

  @override
  State<TutorSeguimientoPage> createState() => _TutorSeguimientoPageState();
}

class _TutorSeguimientoPageState extends State<TutorSeguimientoPage> {
  static const List<String> _tabs = ['TODOS', 'REPORTES', 'AMONESTACIONES', 'AVISOS Y CITATORIOS'];
  int _tab = 0;

  bool _pasa(Reporte r) {
    if (_tab == 1) return r.tipo == TipoDoc.reporte;
    if (_tab == 2) return r.tipo == TipoDoc.amonestacion;
    if (_tab == 3) return r.tipo == TipoDoc.aviso;
    return true;
  }

  Future<void> _solicitarCita(Alumno a) async {
    final c = await showDialog<Cita>(
      context: context,
      builder: (_) => CitaDialog(alumno: a),
    );
    if (!mounted || c == null) return;
    AppData.i.agregarCita(c);
    aviso(context, 'Solicitud de cita enviada a Prefectura');
  }

  void _reglamento() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.menu_book_rounded, size: 36),
        title: const Text('Reglamento Interno de Disciplina'),
        content: const SingleChildScrollView(
          child: Text(
              '• Portar el uniforme completo todos los días.\n'
                  '• Llegar puntual; 3 retardos equivalen a una falta.\n'
                  '• Uso de celular solo con autorización del docente.\n'
                  '• Respeto a compañeros, docentes y personal.\n'
                  '• Cuidar las instalaciones y el material.\n\n'
                  'Medidas: amonestación verbal, reporte en expediente, citatorio al tutor y, en faltas graves, suspensión conforme al reglamento institucional.'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
        ],
      ),
    );
  }

  Widget _tarjeta(Reporte r) {
    final Color c = r.tipo == TipoDoc.amonestacion
        ? N.red
        : (r.tipo == TipoDoc.aviso ? const Color(0xFFE6932A) : const Color(0xFF6B7A90));
    String tipoTxt = 'AVISO / CITATORIO';
    if (r.tipo == TipoDoc.amonestacion) tipoTxt = 'AMONESTACIÓN POR DISCIPLINA';
    if (r.tipo == TipoDoc.reporte) {
      tipoTxt = r.resuelto ? 'REPORTE DE CONDUCTA - RESUELTO' : 'REPORTE DE CONDUCTA';
    }
    final Widget estado = r.resuelto
        ? const Tag(
        text: 'Justificado por Tutor',
        color: Color(0xFF6B7A90),
        icon: Icons.check_circle_rounded)
        : (r.firmado
        ? const Tag(
        text: 'Firmado / Enterado por Tutor',
        color: N.green,
        icon: Icons.check_circle_rounded)
        : const Tag(
        text: 'Pendiente de firma', color: N.orange, icon: Icons.error_rounded));
    final btnColor = r.firmado ? c : N.orange;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.withAlpha(26),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.withAlpha(110)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 6, color: c),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      children: [
                        Text('${fmtCorta(r.fecha)} - ${fmtHora(r.fecha)}',
                            style: const TextStyle(fontSize: 12.5, color: Colors.black54)),
                        Text(tipoTxt,
                            style: TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w900, color: c)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(r.titulo,
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(r.autor,
                        style: const TextStyle(fontSize: 12.5, color: Colors.black54)),
                    const SizedBox(height: 4),
                    Text(r.descripcion,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: 8,
                      spacing: 8,
                      children: [
                        estado,
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: btnColor,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          ),
                          onPressed: () => showDialog<void>(
                            context: context,
                            builder: (_) => DetalleReporteDialog(reporte: r),
                          ),
                          child: Text(r.firmado ? 'VER DETALLES ›' : 'REVISAR Y FIRMAR ›',
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = alumnoDe(widget.usuario);
    return NexcoScaffold(
      children: [
        ..._cabeceraTutor(
          context,
          widget.usuario,
          Icons.gavel_rounded,
          N.pinkDark,
          'SEGUIMIENTO DISCIPLINARIO',
          'Tutor: ${widget.usuario.nombre.toUpperCase()} | Alumno(a): ${a.nombreCompleto} - Grupo: ${a.grupo}',
        ),
        AnimatedBuilder(
          animation: AppData.i,
          builder: (context, _) {
            final todos = AppData.i.reportesDe(a.matricula);
            final graves = todos.where((r) => r.grave).length;
            final amon = todos.where((r) => r.tipo == TipoDoc.amonestacion).length;
            final avisos = todos.where((r) => r.tipo == TipoDoc.aviso).length;
            final regular = graves == 0;
            final lista = todos.where(_pasa).toList();
            return Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.black12),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withAlpha(20),
                          blurRadius: 8,
                          offset: const Offset(0, 3)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Resumen del Periodo',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Tag(text: 'Reportes Totales: ${todos.length}', color: Colors.blueGrey),
                          Tag(text: 'Faltas Graves: $graves', color: N.red),
                          Tag(text: 'Amonestaciones: $amon', color: N.orange),
                          Tag(text: 'Avisos / Citatorios: $avisos', color: const Color(0xFFB58900)),
                          Tag(
                              text: 'Estatus: ${regular ? 'Regular' : 'En seguimiento'}',
                              color: regular ? N.green : N.red),
                        ],
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int i = 0; i < _tabs.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(_tabs[i]),
                            selected: _tab == i,
                            showCheckmark: false,
                            selectedColor: N.red,
                            labelStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: _tab == i ? Colors.white : N.ink),
                            onSelected: (_) => setState(() => _tab = i),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (lista.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No hay registros en esta categoría.'),
                  ),
                for (final r in lista) _tarjeta(r),
                const SizedBox(height: 4),
                GradientButton(
                  text: 'SOLICITAR CITA CON ORIENTACIÓN / TUTORÍA',
                  icon: Icons.event_available_rounded,
                  colors: const [Color(0xFFD62839), Color(0xFFB01E3D)],
                  onPressed: () => _solicitarCita(a),
                ),
              ],
            );
          },
        ),
        const Divider(height: 24),
        LinkRow(
          icon: Icons.support_agent_rounded,
          color: const Color(0xFF2B8FB5),
          text: 'Mesa de Ayuda / Soporte Técnico para Tutores',
          onTap: () => abrir(context, const SoportePage()),
        ),
        LinkRow(
          icon: Icons.picture_as_pdf_rounded,
          color: N.red,
          text: 'Reglamento Interno de Disciplina (PDF)',
          onTap: _reglamento,
        ),
      ],
    );
  }
}

/* ================================================================== */
/* TUTOR: MENSAJES RECIBIDOS                                           */
/* ================================================================== */

class CatInfo {
  final String etiqueta;
  final IconData icono;
  final Color color;
  const CatInfo(this.etiqueta, this.icono, this.color);
}

CatInfo infoCat(Mensaje m) {
  if (m.categoria == CategoriaMsg.urgente) {
    return CatInfo('URGENTE - ${m.remitente.toUpperCase()}', Icons.warning_amber_rounded, N.red);
  }
  if (m.categoria == CategoriaMsg.oficial) {
    return const CatInfo('AVISO OFICIAL', Icons.campaign_rounded, N.orange);
  }
  if (m.categoria == CategoriaMsg.control) {
    return const CatInfo('CONTROL ESCOLAR', Icons.assignment_rounded, Color(0xFF3F6C9E));
  }
  return const CatInfo('EVENTO / CULTURAL', Icons.event_rounded, Color(0xFF7B4FB3));
}

class MensajeDialog extends StatefulWidget {
  final Mensaje mensaje;
  final String matricula;
  const MensajeDialog({super.key, required this.mensaje, required this.matricula});

  @override
  State<MensajeDialog> createState() => _MensajeDialogState();
}

class _MensajeDialogState extends State<MensajeDialog> {
  @override
  Widget build(BuildContext context) {
    final m = widget.mensaje;
    final info = infoCat(m);
    final confirmado = m.confirmados.contains(widget.matricula);
    return AlertDialog(
      title: Text(m.titulo, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Tag(text: info.etiqueta, color: info.color, icon: info.icono),
            const SizedBox(height: 8),
            Text('${fechaMensaje(m.fecha)} · De: ${m.remitente}',
                style: const TextStyle(fontSize: 12.5, color: Colors.black54)),
            const SizedBox(height: 12),
            Text(m.cuerpo, style: const TextStyle(fontSize: 15)),
            if (m.requiereConfirmacion) ...[
              const SizedBox(height: 14),
              if (confirmado)
                const Tag(
                    text: 'Lectura confirmada',
                    color: N.green,
                    icon: Icons.check_circle_rounded)
              else
                const Text('Este aviso solicita confirmación de lectura.',
                    style: TextStyle(fontWeight: FontWeight.w700)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        if (m.requiereConfirmacion && !confirmado)
          FilledButton(
            onPressed: () {
              AppData.i.confirmarLectura(m, widget.matricula);
              setState(() {});
            },
            child: const Text('Confirmar lectura'),
          ),
      ],
    );
  }
}

class TutorMensajesPage extends StatefulWidget {
  final Usuario usuario;
  const TutorMensajesPage({super.key, required this.usuario});

  @override
  State<TutorMensajesPage> createState() => _TutorMensajesPageState();
}

class _TutorMensajesPageState extends State<TutorMensajesPage> {
  final _busqueda = TextEditingController();
  int _tab = 0;

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  bool _esOficial(Mensaje m) =>
      m.categoria == CategoriaMsg.oficial || m.categoria == CategoriaMsg.control;

  bool _pasa(Mensaje m) {
    bool okTab = true;
    if (_tab == 1) okTab = _esOficial(m);
    if (_tab == 2) okTab = m.categoria == CategoriaMsg.urgente;
    if (_tab == 3) okTab = m.categoria == CategoriaMsg.evento;
    final q = sinAcentos(_busqueda.text.trim());
    final okQ = q.isEmpty || sinAcentos('${m.titulo} ${m.cuerpo} ${m.remitente}').contains(q);
    return okTab && okQ;
  }

  void _abrirMensaje(Mensaje m, String mat) {
    AppData.i.marcarLeido(m, mat);
    showDialog<void>(
      context: context,
      builder: (_) => MensajeDialog(mensaje: m, matricula: mat),
    );
  }

  Widget _tarjeta(Mensaje m, String mat) {
    final info = infoCat(m);
    final leido = m.leidos.contains(mat);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: info.color.withAlpha(24),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: info.color.withAlpha(130), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Tag(text: info.etiqueta, color: info.color, icon: info.icono)),
              const SizedBox(width: 8),
              Text(fechaMensaje(m.fecha),
                  style: const TextStyle(fontSize: 12, color: Colors.black54)),
            ],
          ),
          const SizedBox(height: 8),
          Text(m.titulo, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(m.cuerpo,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 8,
            spacing: 8,
            children: [
              leido
                  ? const Tag(text: 'Leído', color: N.green, icon: Icons.check_rounded)
                  : const Tag(text: 'No leído', color: N.orange, icon: Icons.circle),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: leido ? N.orange : info.color,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
                onPressed: () => _abrirMensaje(m, mat),
                child: Text(leido ? 'VER DETALLES ›' : 'LEER MENSAJE ›',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = alumnoDe(widget.usuario);
    return NexcoScaffold(
      children: [
        ..._cabeceraTutor(
          context,
          widget.usuario,
          Icons.campaign_rounded,
          N.orange,
          'MENSAJES RECIBIDOS',
          'Tutor: ${widget.usuario.nombre.toUpperCase()} | Avisos y comunicados oficiales del plantel',
        ),
        NxField(
          controller: _busqueda,
          hint: 'Buscar mensajes o avisos...',
          icon: Icons.search_rounded,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        AnimatedBuilder(
          animation: AppData.i,
          builder: (context, _) {
            final todos = AppData.i.mensajesPara(a.matricula);
            final tabs = <String>[
              'TODOS (${todos.length})',
              'AVISOS OFICIALES (${todos.where(_esOficial).length})',
              'URGENTES (${todos.where((m) => m.categoria == CategoriaMsg.urgente).length})',
              'EVENTOS (${todos.where((m) => m.categoria == CategoriaMsg.evento).length})',
            ];
            final lista = todos.where(_pasa).toList();
            return Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int i = 0; i < tabs.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(tabs[i]),
                            selected: _tab == i,
                            showCheckmark: false,
                            selectedColor: N.orange,
                            labelStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: _tab == i ? Colors.white : N.ink),
                            onSelected: (_) => setState(() => _tab = i),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (lista.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No hay mensajes que coincidan.'),
                  ),
                for (final m in lista) _tarjeta(m, a.matricula),
              ],
            );
          },
        ),
        const Divider(height: 24),
        LinkRow(
          icon: Icons.support_agent_rounded,
          color: const Color(0xFF2B8FB5),
          text: 'Mesa de Ayuda / Soporte Técnico para Tutores',
          onTap: () => abrir(context, const SoportePage()),
        ),
        LinkRow(
          icon: Icons.help_outline_rounded,
          color: N.green,
          text: '¿Tienes dudas con un comunicado? Contactar al Plantel',
          onTap: () => abrir(context, const SoportePage()),
        ),
      ],
    );
  }
}
