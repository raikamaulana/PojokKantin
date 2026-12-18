import 'package:flutter/material.dart';

import 'menu_form_page.dart';

class EditMenuPage extends StatelessWidget {
  const EditMenuPage({super.key, required this.menuId});
  final String menuId;

  @override
  Widget build(BuildContext context) => MenuFormPage(menuId: menuId);
}
