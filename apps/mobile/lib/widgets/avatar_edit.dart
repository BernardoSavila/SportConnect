import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_theme.dart';
import 'user_avatar.dart';

/// Abre a galeria e devolve os bytes e o nome da foto escolhida (null se cancelou).
Future<({Uint8List bytes, String name})?> pickProfilePhoto() async {
  final img = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
  if (img == null) return null;
  return (bytes: await img.readAsBytes(), name: img.name);
}

/// Avatar grande com botão para trocar a foto, usado no diálogo de editar perfil.
/// Mostra a foto recém-escolhida (ainda não enviada) ou a atual.
class AvatarEditField extends StatelessWidget {
  const AvatarEditField({
    super.key,
    required this.name,
    this.avatarUrl,
    this.pickedBytes,
    required this.onPick,
  });

  final String name;
  final String? avatarUrl;
  final Uint8List? pickedBytes;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final preview = pickedBytes != null
        ? ClipOval(child: Image.memory(pickedBytes!, width: 88, height: 88, fit: BoxFit.cover))
        : UserAvatar(name: name, avatarUrl: avatarUrl, size: 88);

    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            preview,
            Material(
              color: AppColors.primaryBlue,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPick,
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.edit, color: Colors.white, size: 16),
                ),
              ),
            ),
          ],
        ),
        TextButton(onPressed: onPick, child: const Text('Alterar foto')),
      ],
    );
  }
}
