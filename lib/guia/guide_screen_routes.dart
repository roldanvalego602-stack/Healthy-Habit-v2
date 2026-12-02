import 'package:flutter/material.dart';
import 'guide_step.dart';
import 'guide_gesture.dart';
import 'guide_target.dart';

/// Recorridos editoriales sobre controles reales, sin acciones automáticas.
/// Las capturas son opcionales y solo se habilitan para contenido no sensible.
class HealthyGuideScreenRoutes {
  const HealthyGuideScreenRoutes._();

  static const supported = <String>{'inicio', 'tienda', 'catalogo', 'perfil'};

  // Instantánea del Inicio real: se actualiza cuando cambian las tarjetas
  // elegidas por el usuario o sus datos de progreso. No es persistente.
  static List<HealthySpotlightStep>? _visibleHomeSteps;

  static void clearHome() => _visibleHomeSteps = null;

  static void updateHome({
    required Set<String> visible,
    required int level,
    required int xp,
    required int coins,
    required int streak,
    required int completed,
    required int total,
    required bool hasMission,
  }) {
    const details = <String, (String, String, IconData)>{
      'level_path': ('Camino de niveles',
          'Abre el recorrido de niveles y revisa tus próximas metas.',
          Icons.route_rounded),
      'progress': ('Estadísticas y progreso',
          'Abre las gráficas e historial de actividades registradas.',
          Icons.insights_rounded),
      'ranking': ('Ranking',
          'Consulta posiciones públicas de la comunidad. '
          'No se conceden premios simplemente por aparecer.',
          Icons.leaderboard_rounded),
      'shortcuts': ('Accesos rápidos',
          'Desde aquí puedes entrar a hábitos, estadísticas y logros.',
          Icons.dashboard_customize_rounded),
      'achievements': ('Próximo logro',
          'Consulta tus logros y los requisitos que faltan para desbloquearlos.',
          Icons.emoji_events_outlined),
      'mascot': ('Mr. Healthy y asistente',
          'El acceso a Mr. Healthy permite pedir orientación sobre la app. '
          'Las tarjetas pueden ocultarse desde Personalizar Inicio.',
          Icons.smart_toy_outlined),
    };
    _visibleHomeSteps = <HealthySpotlightStep>[
      HealthySpotlightStep(
        title: 'Tu Inicio personalizado',
        description: 'Este Inicio se adapta a las tarjetas que elegiste. '
            'Puedes mostrarlas u ocultarlas mediante Personalizar Inicio. '
            'El guía solo explicará las secciones habilitadas.',
        icon: Icons.home_rounded,
        targetKey: HealthyGuideTargets.homeHeader,
      ),
      if (visible.contains('coins'))
        HealthySpotlightStep(
          title: 'Habit Coins',
          description: 'Tu saldo actual es de $coins Habit Coins. '
              'Toca el saldo para abrir la Tienda. '
              'Estas monedas no equivalen a dinero real.',
          icon: Icons.toll_rounded,
          targetKey: HealthyGuideTargets.homeCoins,
        ),
      if (visible.contains('level'))
        HealthySpotlightStep(
          title: 'Nivel y experiencia',
          description: 'Estás en el nivel $level, con $xp puntos '
              'de experiencia acumulados. Esta tarjeta indica '
              'tu avance hacia el siguiente nivel.',
          icon: Icons.insights_rounded,
          targetKey: HealthyGuideTargets.homeLevel,
        ),
      if (visible.contains('stats'))
        HealthySpotlightStep(
          title: 'Estadísticas rápidas',
          description: 'Racha actual: $streak días. '
              'Hábitos completados: $completed de $total. '
              'Toca la racha para consultar su historial.',
          icon: Icons.local_fire_department_rounded,
          targetKey: HealthyGuideTargets.homeStats,
        ),
      if (visible.contains('mission'))
        HealthySpotlightStep(
          title: 'Tu misión del día',
          description: hasMission
              ? 'Hay una actividad activa seleccionada como misión. '
                'Ábrela para consultar su progreso y registrarla.'
              : 'Aún no hay una misión activa. Puedes elegir un hábito '
                'desde la sección Hábitos.',
          icon: Icons.flag_rounded,
          targetKey: HealthyGuideTargets.homeMission,
        ),
      for (final entry in details.entries)
        if (visible.contains(entry.key))
          HealthySpotlightStep(
            title: entry.value.$1,
            description: entry.value.$2,
            icon: entry.value.$3,
            targetKey: null,
          ),
      HealthySpotlightStep(
        title: 'Explora otras secciones',
        description: 'Usa la barra inferior para visitar Hábitos, Tienda, '
            'Catálogo o Perfil. También puedes abrir el chatbot de '
            'Mr. Healthy desde su acceso rápido.',
        icon: Icons.touch_app_rounded,
        targetKey: HealthyGuideTargets.mainNavigation,
      ),
    ];
  }



  static List<HealthySpotlightStep> forSection(String section) {
    switch (section) {
      case 'inicio':
        if (_visibleHomeSteps != null) return _visibleHomeSteps!;
        return [
          HealthySpotlightStep(
            title: 'Tu punto de partida',
            description: 'En esta cabecera encuentras el acceso a tu '
                'perfil y tus avisos. El recorrido es informativo y no '
                'realiza cambios en tu cuenta.',
            icon: Icons.home_rounded,
            targetKey: HealthyGuideTargets.homeHeader,
          ),
          HealthySpotlightStep(
            title: 'Nivel y experiencia',
            description: 'Esta tarjeta presenta tu nivel y tu avance '
                'de experiencia. Puedes ver sus indicadores de cerca; '
                'la ampliación es solo una imagen.',
            icon: Icons.insights_rounded,
            targetKey: HealthyGuideTargets.homeLevel,
            extract: true,
            gesture: HealthyGuideGesture.celebrate,
          ),
          HealthySpotlightStep(
            title: 'Tus Habit Coins',
            description: 'Aquí consultas tu saldo virtual. '
                'Al tocarlo fuera de la guía puedes ir a Tienda; '
                'las monedas no equivalen a dinero real.',
            icon: Icons.toll_rounded,
            targetKey: HealthyGuideTargets.homeCoins,
          ),
          HealthySpotlightStep(
            title: 'Muévete por Healthy Habit',
            description: 'La barra inferior permite abrir Hábitos, '
                'Tienda, Catálogo o Perfil. Este botón de ayuda cambia '
                'su recorrido según la sección.',
            icon: Icons.touch_app_rounded,
            targetKey: HealthyGuideTargets.mainNavigation,
          ),
        ];
      case 'tienda':
        return [
          HealthySpotlightStep(
            title: 'Saldo y tienda',
            description: 'El encabezado muestra tu saldo de Habit Coins. '
                'Son recompensas virtuales y no dinero real.',
            icon: Icons.toll_rounded,
            targetKey: HealthyGuideTargets.shopHeader,
          ),
          HealthySpotlightStep(
            title: 'Filtra los artículos',
            description: 'Selecciona una categoría para explorar '
                'recompensas disponibles. Esta ampliación es solo '
                'informativa; no cambia tus filtros.',
            icon: Icons.category_outlined,
            targetKey: HealthyGuideTargets.shopCategories,
            extract: true,
            gesture: HealthyGuideGesture.inspect,
          ),
          HealthySpotlightStep(
            title: 'Recompensas disponibles',
            description: 'Aquí aparece el catálogo de recompensas. '
                'Antes de confirmar una compra, revisa el costo, '
                'si tienes monedas suficientes y si ya posees el artículo.',
            icon: Icons.storefront_outlined,
            targetKey: HealthyGuideTargets.shopRewards,
          ),
          HealthySpotlightStep(
            title: 'Personaliza en Armario',
            description: 'Este botón abre el Armario, donde puedes '
                'equipar cosméticos y personalizar tu presentación. '
                'La guía no equipa ni compra ningún artículo.',
            icon: Icons.checkroom_outlined,
            targetKey: HealthyGuideTargets.shopWardrobe,
          ),
        ];
      case 'catalogo':
        return [
          HealthySpotlightStep(
            title: 'Secciones del catálogo',
            description: 'Cambia entre Alimentos, Ejercicios, Consejos '
                'y Bebidas usando estas pestañas.',
            icon: Icons.menu_book_rounded,
            targetKey: HealthyGuideTargets.catalogTabs,
          ),
          HealthySpotlightStep(
            title: 'Busca información',
            description: 'Escribe el nombre de un alimento o ejercicio, '
                'un beneficio o un objetivo para buscar en las fichas.',
            icon: Icons.search_rounded,
            targetKey: HealthyGuideTargets.catalogSearch,
            gesture: HealthyGuideGesture.present,
          ),
          HealthySpotlightStep(
            title: 'Filtra por etiquetas',
            description: 'Estos filtros ayudan a reducir resultados '
                'según las etiquetas disponibles. Puedes cambiar '
                'los filtros una vez que cierres la guía.',
            icon: Icons.filter_alt_outlined,
            targetKey: HealthyGuideTargets.catalogFilters,
          ),
          HealthySpotlightStep(
            title: 'Orden y presentación',
            description: 'Aquí puedes ordenar los resultados y elegir '
                'una vista de lista, imágenes, detalles o grupos. '
                'Para comparar fichas compatibles, selecciónalas '
                'desde sus tarjetas.',
            icon: Icons.tune_rounded,
            targetKey: HealthyGuideTargets.catalogOptions,
          ),
        ];
      case 'perfil':
        return [
          HealthySpotlightStep(
            title: 'Tu identidad en Healthy Habit',
            description: 'Revisa tu presentación y los datos visibles '
                'de tu perfil. La guía no captura ni amplía '
                'información personal.',
            icon: Icons.person_outline_rounded,
            targetKey: HealthyGuideTargets.profileIdentity,
          ),
          HealthySpotlightStep(
            title: 'Accesos de perfil',
            description: 'En la cabecera puedes encontrar los controles '
                'de navegación y las acciones disponibles para tu perfil.',
            icon: Icons.edit_outlined,
            targetKey: HealthyGuideTargets.profileHeader,
          ),
          HealthySpotlightStep(
            title: 'Amigos y comunidad',
            description: 'Consulta amistades y accesos a las funciones '
                'sociales. Enviar solicitudes requiere una acción '
                'explícita fuera del recorrido.',
            icon: Icons.people_outline_rounded,
            targetKey: HealthyGuideTargets.profileFriends,
          ),
          HealthySpotlightStep(
            title: 'Configuración',
            description: 'Aquí encuentras los ajustes de la aplicación. '
                'La guía no modifica preferencias ni tu sesión.',
            icon: Icons.settings_outlined,
            targetKey: HealthyGuideTargets.profileSettings,
          ),
        ];
      default:
        return const <HealthySpotlightStep>[];
    }
  }
}
