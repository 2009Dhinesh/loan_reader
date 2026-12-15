import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/vehicle.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/navigation.dart';
import '../../utils/snackbar.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';
import 'vehicle_form_screen.dart';

class VehiclesScreen extends StatefulWidget {
  const VehiclesScreen({super.key});

  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  late Future<List<Vehicle>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<AppSession>().api.vehicles();
  }

  void _reload() {
    setState(() => _future = context.read<AppSession>().api.vehicles());
  }

  Future<void> _openForm([Vehicle? vehicle]) async {
    final changed = await pushScreenAsync<bool>(
      context,
      VehicleFormScreen(vehicle: vehicle),
    );
    if (changed == true && mounted) _reload();
  }

  Future<void> _delete(Vehicle vehicle) async {
    final confirmed = await confirmAction(
      context,
      title: 'Remove vehicle',
      message: 'Remove ${vehicle.registrationNumber} from your garage?',
      confirmLabel: 'Remove',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<AppSession>().api.deleteVehicle(vehicle.id);
      if (!mounted) return;
      showAppSnack(context, 'Vehicle removed.', isSuccess: true);
      _reload();
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: 'My Vehicles',
      subtitle: 'Your saved garage',
      actions: [
        IconButton(
          tooltip: 'Add vehicle',
          onPressed: () => _openForm(),
          icon: const Icon(Icons.add_circle_outline_rounded, size: 23),
        ),
      ],
      body: FutureBuilder<List<Vehicle>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoader(message: 'Loading your garage…');
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return ErrorView(
              message: error is ApiException ? error.message : 'Could not load your vehicles.',
              onRetry: _reload,
            );
          }
          final vehicles = snapshot.data ?? [];
          if (vehicles.isEmpty) {
            return EmptyState(
              title: 'No vehicles yet',
              message: 'Add your car, bike or truck to auto-fill future claims.',
              icon: Icons.garage_rounded,
              actionLabel: 'Add your first vehicle',
              onAction: () => _openForm(),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _future;
            },
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
              itemCount: vehicles.length,
              separatorBuilder: (_, _) => const SizedBox(height: 11),
              itemBuilder: (context, index) {
                final vehicle = vehicles[index];
                return _VehicleCard(
                  vehicle: vehicle,
                  onEdit: () => _openForm(vehicle),
                  onDelete: () => _delete(vehicle),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.vehicle,
    required this.onEdit,
    required this.onDelete,
  });

  final Vehicle vehicle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              gradient: LinearGradient(
                colors: [
                  AppColors.electric.withValues(alpha: 0.3),
                  AppColors.cyan.withValues(alpha: 0.1),
                ],
              ),
              border: Border.all(color: AppColors.electric.withValues(alpha: 0.35)),
            ),
            child: Icon(_iconFor(vehicle.vehicleType), color: AppColors.cyan, size: 26),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        vehicle.registrationNumber,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 0.4),
                      ),
                    ),
                    InfoPill(
                      text: AppFormatLabel.type(vehicle.vehicleType),
                      color: AppColors.cyan,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  vehicle.title.isEmpty ? 'Vehicle details not set' : vehicle.title,
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 7,
                  runSpacing: 6,
                  children: [
                    if (vehicle.manufactureYear != null)
                      _Meta(icon: Icons.calendar_month_rounded, text: '${vehicle.manufactureYear}'),
                    if (vehicle.color != null && vehicle.color!.isNotEmpty)
                      _Meta(icon: Icons.palette_rounded, text: vehicle.color!),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Vehicle actions',
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.edit_rounded, size: 18),
                  title: Text('Edit vehicle'),
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.danger),
                  title: Text('Remove', style: TextStyle(color: AppColors.danger)),
                ),
              ),
            ],
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(Icons.more_vert_rounded, size: 19, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  static IconData _iconFor(String type) {
    switch (type) {
      case 'bike':
        return Icons.two_wheeler_rounded;
      case 'truck':
        return Icons.local_shipping_rounded;
      case 'van':
        return Icons.airport_shuttle_rounded;
      case 'suv':
        return Icons.directions_car_filled_rounded;
      default:
        return Icons.directions_car_rounded;
    }
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted)),
      ],
    );
  }
}

/// Small local label helper to avoid importing the heavy formatter for one call.
class AppFormatLabel {
  AppFormatLabel._();

  static String type(String value) {
    switch (value) {
      case 'suv':
        return 'SUV';
      case 'bike':
        return 'Two-wheeler';
      case 'truck':
        return 'Truck';
      case 'van':
        return 'Van';
      default:
        return 'Car';
    }
  }
}
