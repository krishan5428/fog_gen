import 'package:flutter/material.dart';
import 'package:fog_gen_new/app/design_tokens.dart';


Widget buildContactItem(
  BuildContext context, {
  required IconData icon,
  required String text,
}) {
  return GestureDetector(
    onTap: () {},
    child: Container(
      padding: EdgeInsets.all(15),
      child: Row(
        children: [
          Icon(icon, color: AppPalette.ink, size: 18),
          SizedBox(width: 15),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: AppPalette.ink,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    ),
  );
}
