import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

/// Buzón privado: el usuario crea solicitudes, solo el equipo beta las gestiona.
class HealthyFeedbackScreen extends StatefulWidget {
  const HealthyFeedbackScreen({super.key});

  @override
  State<HealthyFeedbackScreen> createState() => _HealthyFeedbackScreenState();
}

class _HealthyFeedbackScreenState extends State<HealthyFeedbackScreen> {
  final _formKey = GlobalKey<FormState>();
  final _message = TextEditingController();
  String _type = 'Duda';
  bool _sending = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  CollectionReference<Map<String, dynamic>>? get _feedback {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instanceFor(
      app: Firebase.app(), databaseId: 'default',
    ).collection('users').doc(uid).collection('feedback');
  }

  Future<void> _send() async {
    if (_sending || _formKey.currentState?.validate() != true) return;
    final ref = _feedback;
    if (ref == null) return;
    setState(() => _sending = true);
    try {
      await ref.add({
        'type': _type,
        'message': _message.text.trim(),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      _message.clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Comentario recibido. Gracias por ayudarnos con la beta.'),
      ));
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('No se pudo enviar. Revisa tu conexión: $error'),
      ));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = _feedback;
    return Scaffold(
      appBar: AppBar(title: const Text('Comentarios y dudas')),
      body: ref == null
          ? const Center(child: Text('Inicia sesión para enviar comentarios.'))
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                const Text('Ayúdanos a mejorar Healthy Habit',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Cuéntanos qué te gustó, qué no funcionó o qué '
                    'necesitas saber. No incluyas contraseñas, datos médicos '
                    'ni información privada de terceros.'),
                const SizedBox(height: 20),
                Form(
                  key: _formKey,
                  child: Column(children: [
                    DropdownButtonFormField<String>(
                      initialValue: _type,
                      decoration: const InputDecoration(
                        labelText: 'Tipo de mensaje',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Duda', child: Text('Duda')),
                        DropdownMenuItem(value: 'Comentario', child: Text('Comentario')),
                        DropdownMenuItem(value: 'Error', child: Text('Reportar error')),
                      ],
                      onChanged: _sending ? null : (value) {
                        if (value != null) setState(() => _type = value);
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _message,
                      minLines: 4,
                      maxLines: 7,
                      maxLength: 1200,
                      decoration: const InputDecoration(
                        labelText: 'Tu mensaje',
                        hintText: 'Describe tu duda, idea o problema...',
                        border: OutlineInputBorder(),
                      ),
                      validator: (text) =>
                          (text?.trim().length ?? 0) < 15
                              ? 'Escribe al menos 15 caracteres.' : null,
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _sending ? null : _send,
                        icon: const Icon(Icons.send_outlined),
                        label: Text(_sending ? 'Enviando...' : 'Enviar al equipo'),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 26),
                const Text('Mis mensajes enviados',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: ref.orderBy('createdAt', descending: true)
                      .limit(20).snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Text('No se pudo cargar el historial.');
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.data!.docs.isEmpty) {
                      return const Text('Aún no has enviado comentarios.');
                    }
                    return Column(children: [
                      for (final doc in snapshot.data!.docs)
                        Card(child: ListTile(
                          leading: const Icon(Icons.mark_email_read_outlined),
                          title: Text(doc.data()['type']?.toString() ?? 'Mensaje'),
                          subtitle: Text(doc.data()['message']?.toString() ?? ''),
                          isThreeLine: true,
                          trailing: Text(doc.data()['status'] == 'resolved'
                              ? 'Atendido' : 'Recibido',
                            style: Theme.of(context).textTheme.labelSmall),
                        )),
                    ]);
                  },
                ),
              ],
            ),
    );
  }
}
