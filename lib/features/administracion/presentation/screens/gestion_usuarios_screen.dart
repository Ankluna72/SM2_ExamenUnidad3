import 'package:flutter/material.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../data/models/regla_acceso_model.dart';
import '../../data/services/administracion_service.dart';

class UsuarioPersonalModel {
  final String id;
  final String nombres;
  final String apellidos;
  final String usuario;
  final String correo;
  final String rol; // 'GUARDIA'
  final String puertaAsignada;
  final String estado; // 'ACTIVO' o 'INACTIVO'

  const UsuarioPersonalModel({
    required this.id,
    required this.nombres,
    required this.apellidos,
    required this.usuario,
    required this.correo,
    this.rol = 'GUARDIA',
    required this.puertaAsignada,
    this.estado = 'ACTIVO',
  });

  String get nombreCompleto => '$nombres $apellidos'.trim();
  bool get esActivo => estado == 'ACTIVO';

  UsuarioPersonalModel copyWith({
    String? id,
    String? nombres,
    String? apellidos,
    String? usuario,
    String? correo,
    String? rol,
    String? puertaAsignada,
    String? estado,
  }) {
    return UsuarioPersonalModel(
      id: id ?? this.id,
      nombres: nombres ?? this.nombres,
      apellidos: apellidos ?? this.apellidos,
      usuario: usuario ?? this.usuario,
      correo: correo ?? this.correo,
      rol: rol ?? this.rol,
      puertaAsignada: puertaAsignada ?? this.puertaAsignada,
      estado: estado ?? this.estado,
    );
  }
}

class GestionUsuariosScreen extends StatefulWidget {
  final AdministracionService? adminService;

  const GestionUsuariosScreen({super.key, this.adminService});

  @override
  State<GestionUsuariosScreen> createState() => _GestionUsuariosScreenState();
}

class _GestionUsuariosScreenState extends State<GestionUsuariosScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late final AdministracionService _adminService;

  final List<UsuarioPersonalModel> _usuarios = [
    const UsuarioPersonalModel(
      id: '1',
      nombres: 'Jefferson',
      apellidos: 'Rosas Chambilla',
      usuario: 'jr2021072618',
      correo: 'jr2021072618@virtual.upt.pe',
      rol: 'GUARDIA',
      puertaAsignada: 'Puerta Principal - Campus Capanique',
      estado: 'ACTIVO',
    ),
    const UsuarioPersonalModel(
      id: '2',
      nombres: 'Marcos',
      apellidos: 'Vargas Flores',
      usuario: 'guardia_pinto',
      correo: 'seguridad.pinto@virtual.upt.pe',
      rol: 'GUARDIA',
      puertaAsignada: 'Puerta 2 - Av. Pinto',
      estado: 'ACTIVO',
    ),
    const UsuarioPersonalModel(
      id: '3',
      nombres: 'Luis Alberto',
      apellidos: 'Medina Tapia',
      usuario: 'guardia_este',
      correo: 'lmedina@virtual.upt.pe',
      rol: 'GUARDIA',
      puertaAsignada: 'Puerta Peatonal Este',
      estado: 'ACTIVO',
    ),
  ];

  String _filtroEstado = 'TODOS'; // 'TODOS', 'ACTIVO', 'INACTIVO'

  // Estado para Bloqueos de Identidad (Issue #20)
  final TextEditingController _searchUsuarioCtrl = TextEditingController();
  List<Map<String, dynamic>> _usuariosAdminEncontrados = [];
  bool _buscandoAdminUsuarios = false;

  // Estado para Reglas de Acceso (Issue #22)
  List<ReglaAccesoModel> _reglasAcceso = ReglaAccesoModel.obtenerReglasPredeterminadas();
  bool _cargandoReglas = false;

  @override
  void initState() {
    super.initState();
    _adminService = widget.adminService ?? AdministracionService();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      setState(() {});
      if (_tabController.index == 2 && _reglasAcceso.isEmpty) {
        _cargarReglasAcceso();
      }
    });
    _cargarGuardias();
  }

  Future<void> _cargarGuardias() async {
    // 1. Intentar consultar guardias en el backend (requiere token activo)
    try {
      final guardiasServidor = await _adminService.consultarGuardias();
      if (guardiasServidor.isNotEmpty && mounted) {
        setState(() {
          for (final g in guardiasServidor) {
            final usuarioCod = (g['usuario'] as String? ?? '').trim();
            final nombres = (g['nombres'] as String? ?? '').trim();
            final apellidos = (g['apellidos'] as String? ?? '').trim();
            final id = g['id']?.toString() ?? usuarioCod;

            final existe = _usuarios.any((u) =>
                u.id == id ||
                (usuarioCod.isNotEmpty &&
                    u.usuario.toUpperCase() == usuarioCod.toUpperCase()));

            if (!existe && (nombres.isNotEmpty || usuarioCod.isNotEmpty)) {
              _usuarios.add(
                UsuarioPersonalModel(
                  id: id,
                  nombres: nombres.isNotEmpty ? nombres : 'Personal',
                  apellidos: apellidos,
                  usuario: usuarioCod,
                  correo: g['correo'] as String? ??
                      (usuarioCod.isNotEmpty
                          ? '$usuarioCod@virtual.upt.pe'
                          : 'seguridad@virtual.upt.pe'),
                  rol: 'GUARDIA',
                  puertaAsignada: g['punto_acceso_nombre'] as String? ??
                      'Puerta Principal - Campus Capanique',
                  estado: (g['estado'] as String? ?? 'ACTIVO').toUpperCase(),
                ),
              );
            }
          }
        });
      }
    } catch (_) {
      // Si el token no tiene rol administrador o está offline, no interrumpe
    }

    // 2. Comprobar la sesión activa del usuario autenticado (guardia o admin)
    try {
      final storage = FlutterSecureStorageService();
      final token = await storage.obtenerTokenAcceso();
      if (token != null && token.isNotEmpty) {
        final repo = AuthRepository();
        final usuarioSesion = await repo.consultarSesion(token);
        if (mounted) {
          final yaExiste = _usuarios.any((u) =>
              u.usuario.toUpperCase() ==
                  usuarioSesion.codigoInstitucional.toUpperCase() ||
              u.correo.toLowerCase() ==
                  usuarioSesion.correoInstitucional.toLowerCase());
          if (!yaExiste) {
            setState(() {
              _usuarios.insert(
                0,
                UsuarioPersonalModel(
                  id: usuarioSesion.id.toString(),
                  nombres: usuarioSesion.nombres,
                  apellidos: usuarioSesion.apellidos,
                  usuario: usuarioSesion.codigoInstitucional,
                  correo: usuarioSesion.correoInstitucional,
                  rol: usuarioSesion.roles.contains('ADMINISTRADOR')
                      ? 'ADMINISTRADOR'
                      : 'GUARDIA',
                  puertaAsignada: 'Puerta Principal - Campus Capanique',
                  estado: 'ACTIVO',
                ),
              );
            });
          }
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchUsuarioCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarReglasAcceso() async {
    setState(() => _cargandoReglas = true);
    try {
      final reglas = await _adminService.consultarReglasAcceso();
      if (mounted && reglas.isNotEmpty) setState(() => _reglasAcceso = reglas);
    } catch (_) {
      // Entorno offline / mock
    } finally {
      if (mounted) setState(() => _cargandoReglas = false);
    }
  }

  void _toggleRegla(ReglaAccesoModel r) {
    final nuevoActivo = !r.activo;
    final index = _reglasAcceso.indexWhere((x) => x.id == r.id);
    if (index != -1) {
      setState(() {
        _reglasAcceso[index] = r.copyWith(activo: nuevoActivo);
      });
      _adminService.actualizarReglaAcceso(
        r.id,
        _reglasAcceso[index].toJson(),
      ).catchError((_) => r);
    }
  }

  void _abrirModalNuevaRegla() {
    final formKey = GlobalKey<FormState>();
    final nombreCtrl = TextEditingController();
    String rolSeleccionado = 'ESTUDIANTE';
    String accionSeleccionada = 'PERMITIR';
    final horaInicioCtrl = TextEditingController(text: '07:00');
    final horaFinCtrl = TextEditingController(text: '22:00');
    List<int> diasSeleccionados = [1, 2, 3, 4, 5];

    final roles = ['ESTUDIANTE', 'DOCENTE', 'TRABAJADOR'];
    final acciones = ['PERMITIR', 'DENEGAR'];
    final nombresDias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Configurar Regla de Acceso (US-18)',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: nombreCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Nombre de la regla',
                          labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                          hintText: 'Ej. Acceso Tarde Laboratorios',
                          hintStyle: const TextStyle(color: Color(0xFF64748B)),
                          filled: true,
                          fillColor: const Color(0xFF0F172A),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingresa un nombre' : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: rolSeleccionado,
                              dropdownColor: const Color(0xFF1E293B),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: InputDecoration(
                                labelText: 'Rol',
                                labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                                filled: true,
                                fillColor: const Color(0xFF0F172A),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              items: roles.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                              onChanged: (v) => setModalState(() => rolSeleccionado = v ?? 'ESTUDIANTE'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: accionSeleccionada,
                              dropdownColor: const Color(0xFF1E293B),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: InputDecoration(
                                labelText: 'Acción',
                                labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                                filled: true,
                                fillColor: const Color(0xFF0F172A),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              items: acciones.map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
                              onChanged: (v) => setModalState(() => accionSeleccionada = v ?? 'PERMITIR'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: horaInicioCtrl,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Hora inicio (HH:mm)',
                                labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                                filled: true,
                                fillColor: const Color(0xFF0F172A),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              validator: (v) => (v == null || v.isEmpty) ? 'Requerido' : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: horaFinCtrl,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Hora fin (HH:mm)',
                                labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                                filled: true,
                                fillColor: const Color(0xFF0F172A),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              validator: (v) => (v == null || v.isEmpty) ? 'Requerido' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Días de la semana permitidos:',
                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: List.generate(7, (i) {
                          final diaNum = i + 1;
                          final seleccionado = diasSeleccionados.contains(diaNum);
                          return FilterChip(
                            label: Text(nombresDias[i]),
                            selected: seleccionado,
                            selectedColor: const Color(0xFF0284C7),
                            checkmarkColor: Colors.white,
                            labelStyle: TextStyle(
                              color: seleccionado ? Colors.white : const Color(0xFF94A3B8),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                            backgroundColor: const Color(0xFF0F172A),
                            onSelected: (val) {
                              setModalState(() {
                                if (val) {
                                  diasSeleccionados.add(diaNum);
                                } else if (diasSeleccionados.length > 1) {
                                  diasSeleccionados.remove(diaNum);
                                }
                              });
                            },
                          );
                        }),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          if (!formKey.currentState!.validate()) return;
                          final nuevaRegla = ReglaAccesoModel(
                            id: DateTime.now().millisecondsSinceEpoch % 100000,
                            nombre: nombreCtrl.text.trim(),
                            rol: rolSeleccionado,
                            estadoUsuario: 'ACTIVO',
                            accion: accionSeleccionada,
                            diasSemana: diasSeleccionados..sort(),
                            horaInicio: horaInicioCtrl.text.trim(),
                            horaFin: horaFinCtrl.text.trim(),
                            activo: true,
                          );

                          setState(() {
                            _reglasAcceso.insert(0, nuevaRegla);
                          });

                          _adminService.crearReglaAcceso(nuevaRegla.toJson()).catchError((_) => nuevaRegla);

                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFF10B981),
                              content: Text('Regla "${nuevaRegla.nombre}" creada exitosamente.'),
                            ),
                          );
                        },
                        child: const Text('Crear Regla de Acceso', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _abrirModalRegistro([UsuarioPersonalModel? usuarioAEditar]) {
    final formKey = GlobalKey<FormState>();
    final nombresCtrl =
        TextEditingController(text: usuarioAEditar?.nombres ?? '');
    final apellidosCtrl =
        TextEditingController(text: usuarioAEditar?.apellidos ?? '');
    final usuarioCtrl =
        TextEditingController(text: usuarioAEditar?.usuario ?? '');
    final correoCtrl = TextEditingController(text: usuarioAEditar?.correo ?? '');
    final claveCtrl = TextEditingController();
    String puertaSeleccionada = usuarioAEditar?.puertaAsignada ??
        'Puerta Principal - Campus Capanique';

    final puertasDisponibles = [
      'Puerta Principal - Campus Capanique',
      'Puerta 2 - Av. Pinto',
      'Puerta Peatonal Este',
      'Acceso Vehicular Norte',
      'Todas las puertas',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            usuarioAEditar == null
                                ? 'Registrar Nuevo Guardia'
                                : 'Editar Guardia',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close,
                                color: Color(0xFF94A3B8)),
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Indicador de Rol fijo: Guardia de Seguridad
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFF0284C7).withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.shield_outlined,
                                size: 18, color: Color(0xFF38BDF8)),
                            SizedBox(width: 8),
                            Text(
                              'Rol Asignado: Guardia de Seguridad',
                              style: TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Nombres y Apellidos
                      Row(
                        children: [
                          Expanded(
                            child: _CampoTextoModal(
                              controller: nombresCtrl,
                              label: 'Nombres',
                              hint: 'Ej. Juan',
                              validator: (v) => v == null || v.trim().isEmpty
                                   ? 'Obligatorio'
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _CampoTextoModal(
                              controller: apellidosCtrl,
                              label: 'Apellidos',
                              hint: 'Ej. Pérez',
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Obligatorio'
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Usuario y Correo
                      _CampoTextoModal(
                        controller: usuarioCtrl,
                        label: 'Usuario / Código',
                        hint: 'Ej. 2024010203 o guardia_central',
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Ingresa un usuario'
                            : null,
                      ),
                      const SizedBox(height: 12),

                      _CampoTextoModal(
                        controller: correoCtrl,
                        label: 'Correo Institucional',
                        hint: 'usuario@virtual.upt.pe',
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Ingresa un correo institucional';
                          }
                          if (!v.contains('@')) {
                            return 'Formato de correo no válido';
                          }
                          if (!v.endsWith('@virtual.upt.pe') &&
                              !v.endsWith('@upt.pe')) {
                            return 'Debe ser correo institucional (@virtual.upt.pe)';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      // Contraseña inicial
                      if (usuarioAEditar == null) ...[
                        _CampoTextoModal(
                          controller: claveCtrl,
                          label: 'Contraseña Inicial',
                          hint: 'Mínimo 6 caracteres',
                          obscureText: true,
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return 'Ingresa una contraseña';
                            }
                            if (v.length < 6) {
                              return 'Mínimo 6 caracteres';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Puerta / Punto de Acceso Asignado
                      const Text(
                        'Punto de Control / Puerta Asignada:',
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF334155)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: puertaSeleccionada,
                            dropdownColor: const Color(0xFF1E293B),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 13),
                            isExpanded: true,
                            items: puertasDisponibles.map((p) {
                              return DropdownMenuItem<String>(
                                value: p,
                                child: Text(p),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(() => puertaSeleccionada = val);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Botón Guardar
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          if (!formKey.currentState!.validate()) return;

                          final nuevoGuardia = UsuarioPersonalModel(
                            id: usuarioAEditar?.id ??
                                DateTime.now().millisecondsSinceEpoch.toString(),
                            nombres: nombresCtrl.text.trim(),
                            apellidos: apellidosCtrl.text.trim(),
                            usuario: usuarioCtrl.text.trim(),
                            correo: correoCtrl.text.trim(),
                            rol: 'GUARDIA',
                            puertaAsignada: puertaSeleccionada,
                            estado: usuarioAEditar?.estado ?? 'ACTIVO',
                          );

                          setState(() {
                            if (usuarioAEditar != null) {
                              final idx = _usuarios.indexWhere(
                                  (u) => u.id == usuarioAEditar.id);
                              if (idx != -1) _usuarios[idx] = nuevoGuardia;
                            } else {
                              _usuarios.insert(0, nuevoGuardia);
                            }
                          });

                          // Si es nuevo registro, intentar persistir en el backend
                          if (usuarioAEditar == null) {
                            _adminService.crearGuardia({
                              'usuario': usuarioCtrl.text.trim().toUpperCase(),
                              'nombres': nombresCtrl.text.trim(),
                              'apellidos': apellidosCtrl.text.trim(),
                              'contrasena': claveCtrl.text.isNotEmpty
                                  ? claveCtrl.text
                                  : ApiConfig.defaultGuardPassword,
                              'punto_acceso_id': 1,
                              'activo': true,
                            }).catchError((_) => <String, dynamic>{});
                          }

                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFF16A34A),
                              content: Text(
                                'Guardia ${nuevoGuardia.nombreCompleto} registrado correctamente.',
                              ),
                            ),
                          );
                        },
                        child: Text(
                          usuarioAEditar == null
                              ? 'Crear y Habilitar Guardia'
                              : 'Guardar Cambios',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _toggleEstado(UsuarioPersonalModel u) {
    final nuevoEstado = u.esActivo ? 'INACTIVO' : 'ACTIVO';
    final idx = _usuarios.indexWhere((user) => user.id == u.id);
    if (idx != -1) {
      setState(() {
        _usuarios[idx] = u.copyWith(estado: nuevoEstado);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor:
              nuevoEstado == 'ACTIVO' ? const Color(0xFF16A34A) : Colors.orange,
          content: Text(
            'Guardia ${u.nombreCompleto} ahora está $nuevoEstado',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  // --- Modal para Bloquear Usuario (Issue #20) ---
  void _mostrarModalBloqueo(Map<String, dynamic> usuario) {
    final messenger = ScaffoldMessenger.of(context);
    final motivoCtrl = TextEditingController();
    bool indefinido = true;
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDlgState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Text(
            'Bloquear Identidad de ${usuario['nombres'] ?? 'Usuario'}',
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Un bloqueo revoca sesiones, QR y secretos offline del titular. Requiere motivo de 10 a 500 caracteres y confirmación.',
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: motivoCtrl,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Motivo del bloqueo (Confidencial)',
                    labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFF0F172A),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (t.length < 10) return 'Mínimo 10 caracteres';
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  title: const Text('Bloqueo por tiempo indefinido',
                      style: TextStyle(color: Colors.white, fontSize: 13)),
                  value: indefinido,
                  onChanged: (v) => setDlgState(() => indefinido = v ?? true),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar', style: TextStyle(color: Color(0xFF94A3B8))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(ctx);
                try {
                  final uId = usuario['id'] as int;
                  await _adminService.bloquearUsuario(
                    usuarioId: uId,
                    motivo: motivoCtrl.text.trim(),
                    vigenteHasta: indefinido
                        ? null
                        : DateTime.now().add(const Duration(days: 7)),
                  );
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Identidad bloqueada exitosamente.'),
                      backgroundColor: Color(0xFF10B981),
                    ),
                  );
                } catch (e) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('Error al bloquear: $e'),
                      backgroundColor: Colors.red.shade700,
                    ),
                  );
                }
              },
              child: const Text('Confirmar Bloqueo', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final usuariosFiltrados = _usuarios.where((u) {
      if (_filtroEstado == 'TODOS') return true;
      return u.estado == _filtroEstado;
    }).toList();

    final totalActivos = _usuarios.where((u) => u.esActivo).length;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: const Text(
          'Gestión de Guardias de Seguridad',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF38BDF8),
          labelColor: const Color(0xFF38BDF8),
          unselectedLabelColor: const Color(0xFF94A3B8),
          tabs: const [
            Tab(text: 'Guardias', icon: Icon(Icons.shield_outlined, size: 20)),
            Tab(text: 'Bloqueos (US-20)', icon: Icon(Icons.lock_clock, size: 20)),
            Tab(text: 'Reglas (US-22)', icon: Icon(Icons.rule_folder_outlined, size: 20)),
          ],
        ),
      ),
      floatingActionButton: _tabController.index == 0
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFF0284C7),
              icon: const Icon(Icons.shield_outlined, color: Colors.white),
              label: const Text(
                'Nuevo Guardia',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              onPressed: () => _abrirModalRegistro(),
            )
          : _tabController.index == 2
              ? FloatingActionButton.extended(
                  backgroundColor: const Color(0xFF0284C7),
                  icon: const Icon(Icons.rule_folder_outlined, color: Colors.white),
                  label: const Text(
                    'Nueva Regla',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () => _abrirModalNuevaRegla(),
                )
              : null,
      body: TabBarView(
        controller: _tabController,
        children: [
          // PESTAÑA 1: Guardias de Seguridad (Vista original 100% compatible con pruebas)
          SafeArea(
            child: Column(
              children: [
                // Resumen y Filtros
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  color: const Color(0xFF1E293B).withValues(alpha: 0.5),
                  child: Row(
                    children: [
                      const Text(
                        'Filtrar:',
                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                      ),
                      const SizedBox(width: 12),
                      _ChipFiltro(
                        label: 'Todos (${_usuarios.length})',
                        seleccionado: _filtroEstado == 'TODOS',
                        onTap: () => setState(() => _filtroEstado = 'TODOS'),
                      ),
                      const SizedBox(width: 8),
                      _ChipFiltro(
                        label: 'Activos ($totalActivos)',
                        seleccionado: _filtroEstado == 'ACTIVO',
                        onTap: () => setState(() => _filtroEstado = 'ACTIVO'),
                      ),
                      const SizedBox(width: 8),
                      _ChipFiltro(
                        label: 'Inactivos (${_usuarios.length - totalActivos})',
                        seleccionado: _filtroEstado == 'INACTIVO',
                        onTap: () => setState(() => _filtroEstado = 'INACTIVO'),
                      ),
                    ],
                  ),
                ),

                // Lista de Guardias
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _cargarGuardias,
                    color: const Color(0xFF38BDF8),
                    child: usuariosFiltrados.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 100),
                              Center(
                                child: Text(
                                  'No se encontraron guardias con ese filtro.',
                                  style: TextStyle(color: Color(0xFF94A3B8)),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
                            itemCount: usuariosFiltrados.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                            final u = usuariosFiltrados[index];
                            final activo = u.esActivo;

                            return Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E293B),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: activo
                                      ? const Color(0xFF334155)
                                      : const Color(0xFF991B1B).withValues(alpha: 0.5),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundColor: activo
                                            ? const Color(0xFF0284C7).withValues(alpha: 0.2)
                                            : const Color(0xFFEF4444).withValues(alpha: 0.2),
                                        child: Icon(
                                          Icons.person,
                                          color: activo
                                              ? const Color(0xFF38BDF8)
                                              : const Color(0xFFEF4444),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              u.nombreCompleto,
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                            Text(
                                              'Usuario: ${u.usuario} · ${u.correo}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF94A3B8),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: activo
                                              ? const Color(0xFF16A34A).withValues(alpha: 0.2)
                                              : const Color(0xFFEF4444).withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: activo
                                                ? const Color(0xFF16A34A)
                                                : const Color(0xFFEF4444),
                                          ),
                                        ),
                                        child: Text(
                                          u.estado,
                                          style: TextStyle(
                                            color: activo
                                                ? const Color(0xFF4ADE80)
                                                : const Color(0xFFF87171),
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(color: Color(0xFF334155), height: 20),
                                  Row(
                                    children: [
                                      const Icon(Icons.door_front_door_outlined,
                                          size: 16, color: Color(0xFF94A3B8)),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Asignación: ${u.puertaAsignada}',
                                          style: const TextStyle(
                                            color: Color(0xFFCBD5E1),
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.edit,
                                            size: 18, color: Color(0xFF38BDF8)),
                                        tooltip: 'Editar guardia',
                                        onPressed: () => _abrirModalRegistro(u),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          activo ? Icons.block : Icons.check_circle,
                                          size: 18,
                                          color: activo ? Colors.orange : Colors.green,
                                        ),
                                        tooltip: activo ? 'Deshabilitar' : 'Habilitar',
                                        onPressed: () => _toggleEstado(u),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                  ),
                ),
              ],
            ),
          ),

          // PESTAÑA 2: Búsqueda y Bloqueo de Identidades (Issues #19 y #20)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _searchUsuarioCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Buscar usuario por código o correo...',
                      hintStyle: const TextStyle(color: Color(0xFF64748B)),
                      prefixIcon: const Icon(Icons.search, color: Color(0xFF38BDF8)),
                      filled: true,
                      fillColor: const Color(0xFF1E293B),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.search, color: Color(0xFF38BDF8)),
                        onPressed: () async {
                          final q = _searchUsuarioCtrl.text.trim();
                          if (q.isEmpty) return;
                          final messenger = ScaffoldMessenger.of(context);
                          setState(() => _buscandoAdminUsuarios = true);
                          try {
                            final res = await _adminService.consultarUsuariosAdmin(buscar: q);
                            if (mounted) setState(() => _usuariosAdminEncontrados = res);
                          } catch (e) {
                            messenger.showSnackBar(
                              SnackBar(content: Text('Error: $e')),
                            );
                          } finally {
                            if (mounted) setState(() => _buscandoAdminUsuarios = false);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_buscandoAdminUsuarios)
                    const Center(child: CircularProgressIndicator())
                  else
                    Expanded(
                      child: _usuariosAdminEncontrados.isEmpty
                          ? const Center(
                              child: Text(
                                'Ingresa un código o correo institucional para buscar.',
                                style: TextStyle(color: Color(0xFF64748B)),
                              ),
                            )
                          : ListView.builder(
                              itemCount: _usuariosAdminEncontrados.length,
                              itemBuilder: (context, i) {
                                final usr = _usuariosAdminEncontrados[i];
                                return Card(
                                  color: const Color(0xFF1E293B),
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ListTile(
                                    leading: const Icon(Icons.person, color: Color(0xFF38BDF8)),
                                    title: Text(
                                      '${usr['nombres'] ?? ''} ${usr['apellidos'] ?? ''}',
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                    ),
                                    subtitle: Text(
                                      'Cód: ${usr['codigo_institucional']} · Estado: ${usr['estado']}',
                                      style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                                    ),
                                    trailing: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFFEF4444),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      ),
                                      onPressed: () => _mostrarModalBloqueo(usr),
                                      child: const Text('Bloquear', style: TextStyle(color: Colors.white, fontSize: 12)),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                ],
              ),
            ),
          ),

          // PESTAÑA 3: Reglas Configurables de Acceso (Issue #22 / US-18)
          SafeArea(
            child: _cargandoReglas
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                    itemCount: _reglasAcceso.length,
                    itemBuilder: (context, i) {
                      final r = _reglasAcceso[i];
                      final permite = r.esPermitir;
                      final nombresDiasCortos = ['', 'L', 'M', 'M', 'J', 'V', 'S', 'D'];

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: r.activo
                                ? (permite ? const Color(0xFF059669) : const Color(0xFFDC2626))
                                : const Color(0xFF334155),
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  permite ? Icons.check_circle_rounded : Icons.do_not_disturb_on_rounded,
                                  color: permite ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    r.nombre,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                Switch(
                                  value: r.activo,
                                  activeThumbColor: const Color(0xFF38BDF8),
                                  onChanged: (_) => _toggleRegla(r),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: (permite ? const Color(0xFF059669) : const Color(0xFFDC2626)).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    r.accion,
                                    style: TextStyle(
                                      color: permite ? const Color(0xFF34D399) : const Color(0xFFF87171),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0369A1).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Rol: ${r.rol}',
                                    style: const TextStyle(
                                      color: Color(0xFF38BDF8),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF334155),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.access_time_rounded, size: 12, color: Color(0xFFCBD5E1)),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${r.horaInicio} - ${r.horaFin}',
                                        style: const TextStyle(
                                          color: Color(0xFFCBD5E1),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Text(
                                  'Días: ',
                                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                                ),
                                const SizedBox(width: 4),
                                ...List.generate(7, (dIdx) {
                                  final numDia = dIdx + 1;
                                  final incluido = r.diasSemana.contains(numDia);
                                  return Container(
                                    margin: const EdgeInsets.only(right: 4),
                                    width: 18,
                                    height: 18,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: incluido
                                          ? const Color(0xFF0284C7)
                                          : const Color(0xFF0F172A),
                                      border: Border.all(
                                        color: incluido
                                            ? const Color(0xFF38BDF8)
                                            : const Color(0xFF334155),
                                      ),
                                    ),
                                    child: Text(
                                      nombresDiasCortos[numDia],
                                      style: TextStyle(
                                        color: incluido ? Colors.white : const Color(0xFF64748B),
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ChipFiltro extends StatelessWidget {
  final String label;
  final bool seleccionado;
  final VoidCallback onTap;

  const _ChipFiltro({
    required this.label,
    required this.seleccionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: seleccionado
              ? const Color(0xFF0284C7)
              : const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: seleccionado
                ? const Color(0xFF38BDF8)
                : const Color(0xFF334155),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: seleccionado ? Colors.white : const Color(0xFF94A3B8),
            fontSize: 12,
            fontWeight: seleccionado ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

class _CampoTextoModal extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final bool obscureText;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;

  const _CampoTextoModal({
    required this.controller,
    required this.label,
    required this.hint,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
            filled: true,
            fillColor: const Color(0xFF0F172A),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFF334155)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFF334155)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFF0284C7)),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFEF4444)),
            ),
          ),
          validator: validator,
        ),
      ],
    );
  }
}
