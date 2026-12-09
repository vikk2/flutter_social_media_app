import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';

const Color _kBrand = Color(0xFF00003C);

/// The brand blue pulled either side of itself, so a button's face can be lit
/// across it rather than filled flat.
const Color _kBrandLight = Color(0xFF26264F);
const Color _kBrandDark = Color(0xFF00002A);

/// The decoration a [NeuField] expects: nothing at all.
///
/// The groove around the field is what draws the input now, so a fill or a
/// border here would sit on top of the shape rather than being it.
InputDecoration neuFieldDecoration(String label, {Widget? suffixIcon}) {
  return InputDecoration(
    labelText: label,
    floatingLabelBehavior: FloatingLabelBehavior.never,
    labelStyle: GoogleFonts.poppins(fontSize: 14, color: Colors.blueGrey),
    suffixIcon: suffixIcon,
    // An IconButton defaults to a 48pt target, which would make a field with
    // one taller than its neighbours. The row is already a comfortable tap
    // target, so the icon is allowed to be just the icon.
    suffixIconConstraints: const BoxConstraints(minWidth: 24, minHeight: 24),
    // The well supplies the padding, so the field adds none of its own.
    border: InputBorder.none,
    isCollapsed: true,
    // Errors are drawn under the well by [NeuField], not inside it — a message
    // in the groove reads as something you typed.
    errorStyle: const TextStyle(height: 0, fontSize: 0),
  );
}

/// A text field carved into the surface.
///
/// A groove is the right shape for an input: it's the one control you put
/// something *into*, and the raised treatment is reserved for things you press.
///
/// The validation message is drawn below the well rather than inside it, for
/// the reason [neuFieldDecoration] gives.
class NeuField extends StatefulWidget {
  final TextEditingController controller;
  final InputDecoration decoration;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;

  const NeuField({
    required this.controller,
    required this.decoration,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    super.key,
  });

  @override
  State<NeuField> createState() => _NeuFieldState();
}

class _NeuFieldState extends State<NeuField> {
  String? _error;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NeuInset(
          radius: 20,
          depth: 6,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: TextFormField(
            controller: widget.controller,
            obscureText: widget.obscureText,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            cursorColor: _kBrand,
            style: GoogleFonts.poppins(fontSize: 15),
            decoration: widget.decoration,
            validator: (value) {
              final message = widget.validator?.call(value);
              // The form runs validators mid-frame, so the repaint that shows
              // the message has to wait for the frame to finish.
              if (message != _error) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() => _error = message);
                });
              }
              return message;
            },
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 0, 0),
            child: Text(
              _error!,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: const Color(0xFFE53935),
              ),
            ),
          ),
      ],
    );
  }
}

/// The primary action, standing proud of the surface until you press it.
///
/// Keeps its brand fill rather than the surface colour — this is the one thing
/// on an auth screen that should pull, and a button moulded out of the
/// background asks to be found rather than pressed. The light and shadow still
/// come from the surface, so it reads as sitting on it, not pasted over it.
class NeuSubmitButton extends StatefulWidget {
  final String label;
  final bool loading;
  final VoidCallback onTap;

  const NeuSubmitButton({
    required this.label,
    required this.loading,
    required this.onTap,
    super.key,
  });

  @override
  State<NeuSubmitButton> createState() => _NeuSubmitButtonState();
}

class _NeuSubmitButtonState extends State<NeuSubmitButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final child = Center(
      child: widget.loading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
          : Text(
              widget.label,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
    );

    // Pressed and loading are the same picture: both mean the button has
    // already been taken, so neither should still look pressable.
    final down = _pressed || widget.loading;

    return GestureDetector(
      onTapDown: widget.loading ? null : (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.loading ? null : widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        width: double.infinity,
        // Fixed rather than set by padding, so the two states are the same size
        // and the form doesn't twitch on press.
        height: 50,
        // Travels into the surface as well as being shaded into it, so the
        // press is a movement and not only a repaint.
        transform: Matrix4.translationValues(0, down ? 2 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          // A flat fill reads as a plain button no matter what the shadows do.
          // The tilt across the face is what makes it look moulded: lit from
          // the top-left when raised, and the other way round when pressed.
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: down
                ? const [_kBrandDark, _kBrandLight]
                : const [_kBrandLight, _kBrandDark],
          ),
          // Down, the outer pair collapses to a tight seat: a button pressed
          // into the surface casts nothing.
          boxShadow: down
              ? const [
                  BoxShadow(
                    color: kNeuShadowDeep,
                    offset: Offset(1, 1),
                    blurRadius: 3,
                  ),
                ]
              : neuExtruded(distance: 6, blur: 12),
        ),
        child: child,
      ),
    );
  }
}
