import 'package:flutter/material.dart';

import '../providers.dart';
import '../theme.dart';
import 'login_screen.dart';

class ProviderScreen extends StatelessWidget {
  const ProviderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: CustomScrollView(slivers: [
            SliverAppBar.large(title: Text(canPop ? 'Ajouter un compte' : kAppName)),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text('Choisissez votre fournisseur de messagerie. Vos identifiants restent sur cet appareil.'),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final p = kProviders[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Material(
                        color: cardColor(context),
                        borderRadius: BorderRadius.circular(kRadius),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          leading: CircleAvatar(
                              backgroundColor: p.color, child: Icon(p.icon, color: Colors.white)),
                          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(p.id == 'gmail' ? 'Connexion avec Google (OAuth2)' : (p.requiresOAuth ? 'OAuth2 requis' : (p.isManual ? 'Autodétection ou réglages manuels' : 'Réglages automatiques'))),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context)
                              .push(MaterialPageRoute(builder: (_) => LoginScreen(provider: p))),
                        ),
                      ),
                    );
                  },
                  childCount: kProviders.length,
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
