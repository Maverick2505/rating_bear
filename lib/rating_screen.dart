import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:rive/rive.dart';

class RatingScreen extends StatefulWidget {
  const RatingScreen({super.key});

  @override
  State<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends State<RatingScreen> {
  // Rive related
  // Controlador actual de la State Machine (se re-crea en cada reload)
  StateMachineController? controller;

  // Inputs / triggers 
  SMINumber? ratingInput;   // "rating" (SMINumber)
  SMITrigger? trigSuccess;  // "trigSuccess"
  SMITrigger? trigFail;     // "trigFail"
  SMITrigger? trigNeutral;  // "trigNeutral"

  // Key para forzar recarga del widget Rive (cambiando la key se recrea todo)
  Key _riveKey = UniqueKey();

  // Completer que será completado desde onInit del Rive cuando esté listo
  Completer<void>? _riveReady;

  // UI / estado
  double _currentRating = 3.0;
  bool _isSubmitting = false;

  
  // Inicialización de Rive
  // onInit se llama cuando Rive carga la nueva instancia del artboard.
  // Aquí creamos el StateMachineController y guardamos los inputs/triggers.
  void _onRiveInit(Artboard artboard) {
    // Crea el StateMachineController desde el artboard (nombre: "Login Machine")
    final c = StateMachineController.fromArtboard(artboard, 'Login Machine');

    // Si no se pudo crear, salimos (tal vez nombre distinto en tu .riv)
    if (c == null) {
      // Si esperábamos que se inicializara, completamos para evitar bloqueos
      _riveReady?.complete();
      return;
    }

    // Añadimos el controlador al artboard
    artboard.addController(c);

    // Guardamos la referencia (reemplaza la anterior)
    controller = c;

    // Buscamos los inputs/triggers por nombre
    ratingInput = controller!.findSMI('rating') as SMINumber?;
    trigSuccess = controller!.findSMI('trigSuccess') as SMITrigger?;
    trigFail = controller!.findSMI('trigFail') as SMITrigger?;
    trigNeutral = controller!.findSMI('trigNeutral') as SMITrigger?;

    // Si alguien está esperando la inicialización, lo notificamos
    if (_riveReady != null && !_riveReady!.isCompleted) {
      _riveReady!.complete();
    }
  }

  // Forzar recarga del Rive y esperar a que esté listo
  // Cambiamos la key del widget Rive para que Flutter lo vuelva a crear.
  // Devolvemos un Future que completa cuando onInit() haya corrido.
  Future<void> _resetAndWaitRive({Duration timeout = const Duration(seconds: 2)}) async {
    // Nueva completer
    _riveReady = Completer<void>();

    // Cambiamos la key para forzar reconstrucción del widget Rive
    setState(() {
      _riveKey = ValueKey(DateTime.now().millisecondsSinceEpoch);
      // Además limpiamos referencias anteriores para evitar confusiones
      controller = null;
      ratingInput = null;
      trigSuccess = null;
      trigFail = null;
      trigNeutral = null;
    });

    // Esperamos a que onInit complete, con timeout por seguridad
    try {
      await _riveReady!.future.timeout(timeout);
    } catch (e) {
      // Si dio timeout o error, no hacemos crash: seguimos adelante
      // (quizá la nueva instancia tardó, en ese caso intentaremos usar lo que haya)
    } finally {
      // Limpieza de la completer para evitar futuros usos incorrectos
      _riveReady = null;
    }
  }

  // Lógica al presionar Submit
  Future<void> _submitRating() async {
    if (_isSubmitting) return; // evita múltiples taps
    setState(() => _isSubmitting = true);

    // 1) Forzamos recarga del Rive para garantizar estado "limpio".
    //    Esto recrea el artboard y el StateMachineController
    await _resetAndWaitRive();

    // 2) Actualizamos el input numérico (si existe)
    ratingInput?.value = _currentRating;

    // 3) Pequeña espera para dar tiempo a Rive a procesar input (muy corta)
    await Future.delayed(const Duration(milliseconds: 120));

    // 4) Disparamos el trigger correspondiente según el rating
    if (_currentRating <= 2.0) {
      trigFail?.fire();
    } else if (_currentRating >= 4.0) {
      trigSuccess?.fire();
    } else {
      trigNeutral?.fire();
    }

    // 5) Pequeña espera para que la animación se vea (ajusta según tu animación)
    await Future.delayed(const Duration(milliseconds: 700));

    // 6) Habilitamos botón de nuevo
    if (!mounted) return;
    setState(() => _isSubmitting = false);
  }

  
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        // Padding general
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Rive: usamos la key dinámica (_riveKey) y onInit para inicializar
              SizedBox(
                width: size.width,
                height: 240,
                child: RiveAnimation.asset(
                  'assets/animated_login_character.riv',
                  key: _riveKey, // importante: cambiar la key fuerza reload
                  stateMachines: const ['Login Machine'],
                  onInit: _onRiveInit,
                ),
              ),

              const SizedBox(height: 12),
              const Text(
                'Enjoying Souter?',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'How many stars would you give?',
                style: TextStyle(color: Colors.blueGrey),
              ),
              const SizedBox(height: 20),

              // Rating bar 
              Center(
                child: RatingBar.builder(
                  initialRating: _currentRating,
                  minRating: 1,
                  direction: Axis.horizontal,
                  itemCount: 5,
                  itemSize: 44,
                  itemPadding: const EdgeInsets.symmetric(horizontal: 6),
                  itemBuilder: (context, _) => const Icon(
                    Icons.star,
                    color: Colors.amber,
                  ),
                  onRatingUpdate: (rating) {
                    setState(() => _currentRating = rating);
                  },
                ),
              ),

              const SizedBox(height: 28),

              // Botón submit con loader
              SizedBox(
                width: size.width,
                child: MaterialButton(
                  height: 50,
                  color: Colors.purple,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onPressed: _isSubmitting ? null : _submitRating,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation(Colors.white),
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Submit Rating',
                          style: TextStyle(color: Colors.white, fontSize: 16),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  
  @override
  void dispose() {
    if (_riveReady != null && !_riveReady!.isCompleted) {
      _riveReady!.complete();
    }
    super.dispose();
  }
}
