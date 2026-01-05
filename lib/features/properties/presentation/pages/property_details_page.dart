import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/models/property_model.dart';
import '../../../../core/utils/formatters.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../comparison/providers/comparison_provider.dart';
import '../../providers/properties_provider.dart';
import '../../providers/ratings_provider.dart';
import '../widgets/image_gallery.dart';
import '../widgets/property_features.dart';
import '../widgets/property_rating_summary.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class PropertyDetailsPage extends ConsumerWidget {
  final String propertyId;

  const PropertyDetailsPage({
    super.key,
    required this.propertyId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final propertiesState = ref.watch(propertiesProvider);
    final property = propertiesState.properties.firstWhere(
      (p) => p.id == propertyId,
      orElse: () => throw Exception('Property not found'),
    );
    final isFavorite =
        ref.read(propertiesProvider.notifier).isFavorite(propertyId);
    final isInComparison =
        ref.watch(comparisonProvider.notifier).isInComparison(propertyId);
    ref.watch(comparisonProvider);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // App Bar with Image
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: ImageGallery(images: property.images),
            ),
            actions: [
              IconButton(
                icon: Icon(
                  isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: isFavorite ? Colors.red : Colors.white,
                ),
                onPressed: () {
                  ref
                      .read(propertiesProvider.notifier)
                      .toggleFavorite(propertyId);
                },
              ),
              IconButton(
                icon: Icon(
                  isInComparison ? Icons.compare_arrows : Icons.compare,
                  color: isInComparison ? Colors.amber : Colors.white,
                ),
                onPressed: () {
                  _toggleComparison(context, ref, property, isInComparison);
                },
                tooltip:
                    isInComparison ? 'إزالة من المقارنة' : 'إضافة للمقارنة',
              ),
              IconButton(
                icon: const Icon(Icons.share, color: Colors.white),
                onPressed: () {
                  _shareProperty(context, property);
                },
              ),
            ],
          ),

          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppConstants.defaultPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Price and Status
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Formatters.formatPrice(property.price,
                                currency: property.currency),
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  color: Theme.of(context).primaryColor,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          if (property.listingType == ListingType.forRent)
                            Text(
                              'شهرياً',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Colors.grey,
                                  ),
                            ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _getListingTypeColor(property.listingType),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          property.listingType.displayName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Title
                  Text(
                    property.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),

                  const SizedBox(height: 24),

                  // Property Stats (Basic Info: Rooms and Area)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius:
                          BorderRadius.circular(AppConstants.defaultRadius),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        if (property.bedrooms > 0)
                          _buildStatItem(
                            context,
                            Icons.bed,
                            '${property.bedrooms}',
                            'غرف نوم',
                          ),
                        if (property.bathrooms > 0)
                          _buildStatItem(
                            context,
                            Icons.bathtub,
                            '${property.bathrooms}',
                            'حمامات',
                          ),
                        _buildStatItem(
                          context,
                          Icons.square_foot,
                          '${property.area.toInt()}',
                          'م²',
                        ),
                        _buildStatItem(
                          context,
                          Icons.visibility,
                          '${property.views}',
                          'مشاهدة',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Exact Location on Map
                  Text(
                    'الموقع الدقيق على الخريطة',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 250,
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
                      child: GoogleMap(
                        initialCameraPosition: CameraPosition(
                          target: LatLng(
                            property.location.latitude ?? 14.0,
                            property.location.longitude ?? 44.0,
                          ),
                          zoom: 16,
                        ),
                        markers: {
                          if (property.location.latitude != null && property.location.longitude != null)
                            Marker(
                              markerId: MarkerId(property.id),
                              position: LatLng(
                                property.location.latitude!,
                                property.location.longitude!,
                              ),
                              infoWindow: InfoWindow(
                                title: property.title,
                                snippet: property.location.address,
                              ),
                            ),
                        },
                        mapType: MapType.normal,
                        myLocationButtonEnabled: true,
                        myLocationEnabled: true,
                        zoomControlsEnabled: true,
                        compassEnabled: true,
                        onMapCreated: (GoogleMapController controller) {
                          // يمكن حفظ الـ controller إذا لزم
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Location Text
                  Text(
                    'العنوان',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.location_on, color: Colors.grey),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          property.location.address,
                          style:
                              Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    color: Colors.grey[600],
                                  ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Detailed Description
                  Text(
                    'الوصف التفصيلي',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    property.description,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          height: 1.6,
                        ),
                  ),

                  const SizedBox(height: 24),

                  // Property Features
                  if (property.features.isNotEmpty) ...[
                    Text(
                      'مميزات العقار',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    PropertyFeatures(features: property.features),
                    const SizedBox(height: 24),
                  ],

                  // Ratings Section
                  PropertyRatingSummaryWidget(
                    propertyId: propertyId,
                    propertyTitle: property.title,
                  ),
                  const SizedBox(height: 24),

                  // Published Badge
                  if (property.reviewStatus == ReviewStatus.published &&
                      property.publishedAt != null) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius:
                            BorderRadius.circular(AppConstants.defaultRadius),
                        border:
                            Border.all(color: Colors.green.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.verified, color: Colors.green),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'تمت الموافقة',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                                Text(
                                  'تاريخ النشر: ${Formatters.formatDate(property.publishedAt!)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.green,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),

      // Sticky CTA: Contact Owner Button
      bottomNavigationBar: Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).padding.bottom,
          left: AppConstants.defaultPadding,
          right: AppConstants.defaultPadding,
          top: 16,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              offset: const Offset(0, -1),
              blurRadius: 10,
              color: Colors.black.withOpacity(0.1),
            ),
          ],
        ),
        child: ElevatedButton.icon(
          onPressed: () {
            final contactPhone = property.contactPhonePublic ?? property.owner?.phone;
            if (contactPhone != null && contactPhone.isNotEmpty) {
              if (property.contactWhatsapp) {
                _openWhatsApp(context, contactPhone);
              } else {
                _makeCall(context, contactPhone);
              }
            } else {
              _sendMessage(context, property);
            }
          },
          icon: const Icon(Icons.phone, color: Colors.white),
          label: const Text(
            'الاتصال بالمالك',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).primaryColor,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
            ),
            minimumSize: const Size(double.infinity, 56),
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(
      BuildContext context, IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: Theme.of(context).primaryColor),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey,
              ),
        ),
      ],
    );
  }

  Color _getListingTypeColor(ListingType listingType) {
    switch (listingType) {
      case ListingType.forSale:
        return Colors.green;
      case ListingType.forRent:
        return Colors.blue;
    }
  }

  void _shareProperty(BuildContext context, PropertyModel property) {
    final shareText = '''
🏠 ${property.title}

💰 السعر: ${Formatters.formatPrice(property.price, currency: property.currency)}
📍 الموقع: ${property.location.address}
📐 المساحة: ${property.area.toInt()} م²
🛏️ الغرف: ${property.bedrooms}
🚿 الحمامات: ${property.bathrooms}

${property.description}

تطبيق دليلك السكني - العقارات في اليمن
    ''';

    Clipboard.setData(ClipboardData(text: shareText));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم نسخ تفاصيل العقار'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _makeCall(BuildContext context, String phoneNumber) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('اتصال بالمالك'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('هل تريد الاتصال بمالك العقار؟'),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.phone, color: Colors.green),
                  const SizedBox(width: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      Formatters.formatPhoneNumber(phoneNumber),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Clipboard.setData(ClipboardData(text: phoneNumber));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تم نسخ رقم الهاتف'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            child: const Text('نسخ الرقم'),
          ),
        ],
      ),
    );
  }

  void _openWhatsApp(BuildContext context, String phoneNumber) {
    // TODO: Implement actual URL launching
    Clipboard.setData(ClipboardData(text: phoneNumber));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم نسخ رقم واتساب'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _toggleComparison(BuildContext context, WidgetRef ref,
      PropertyModel property, bool isInComparison) {
    if (isInComparison) {
      ref.read(comparisonProvider.notifier).removeFromComparison(property.id);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تمت إزالة العقار من قائمة المقارنة'),
          backgroundColor: Colors.orange,
        ),
      );
    } else {
      ref.read(comparisonProvider.notifier).addToComparison(property);

      final error = ref.read(comparisonProvider).error;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: Colors.red,
          ),
        );
        ref.read(comparisonProvider.notifier).clearError();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('تمت إضافة العقار إلى قائمة المقارنة'),
            backgroundColor: Colors.green,
            action: SnackBarAction(
              label: 'عرض المقارنة',
              textColor: Colors.white,
              onPressed: () {
                context.push('/comparison');
              },
            ),
          ),
        );
      }
    }
  }

  void _sendMessage(BuildContext context, PropertyModel property) {
    final messageController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إرسال رسالة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('رسالة إلى ${property.owner?.name ?? 'مالك العقار'}'),
            const SizedBox(height: 16),
            TextField(
              controller: messageController,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'اكتب رسالتك هنا...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              if (messageController.text.trim().isNotEmpty) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('تم إرسال الرسالة بنجاح'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('إرسال'),
          ),
        ],
      ),
    );
  }
}
