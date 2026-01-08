class Freight {
  final int? cargoBookingId;
  final String? cargoCode;
  
  // Trip info
  final int? tripId;
  final String? routeName;
  final DateTime? departureTime;
  
  // Sender & Receiver info (essential for driver)
  final String? senderName;
  final String? senderPhone;
  final String? receiverName;
  final String? receiverPhone;
  
  // Cargo details
  final String? cargoType;
  final String? cargoTypeDisplay;
  final double? weight;
  
  // Locations (essential for driver)
  final String? pickupLocationName;
  final String? dropoffLocationName;
  
  // Status (essential for driver)
  final String? status;
  final String? statusDisplay;
  
  // Fee info
  final double? totalAmount;
  
  // Timestamps
  final DateTime? createdAt;
  final DateTime? deliveredAt;
  
  // Images (for verification)
  final List<String>? images;

  Freight({
    this.cargoBookingId,
    this.cargoCode,
    this.tripId,
    this.routeName,
    this.departureTime,
    this.senderName,
    this.senderPhone,
    this.receiverName,
    this.receiverPhone,
    this.cargoType,
    this.cargoTypeDisplay,
    this.weight,
    this.pickupLocationName,
    this.dropoffLocationName,
    this.status,
    this.statusDisplay,
    this.totalAmount,
    this.createdAt,
    this.deliveredAt,
    this.images,
  });

  factory Freight.fromJson(Map<String, dynamic> json) {
    return Freight(
      cargoBookingId: json['cargoBookingId'],
      cargoCode: json['cargoCode'],
      tripId: json['tripId'],
      routeName: json['routeName'],
      departureTime: json['departureTime'] != null ? DateTime.parse(json['departureTime']) : null,
      senderName: json['senderName'],
      senderPhone: json['senderPhone'],
      receiverName: json['receiverName'],
      receiverPhone: json['receiverPhone'],
      cargoType: json['cargoType'],
      cargoTypeDisplay: json['cargoTypeDisplay'],
      weight: json['weight']?.toDouble(),
      pickupLocationName: json['pickupLocationName'],
      dropoffLocationName: json['dropoffLocationName'],
      status: json['status'],
      statusDisplay: json['statusDisplay'],
      totalAmount: json['totalAmount']?.toDouble(),
      createdAt: json['createdAt'] != null ? DateTime.parse(json['createdAt']) : null,
      deliveredAt: json['deliveredAt'] != null ? DateTime.parse(json['deliveredAt']) : null,
      images: json['images'] != null ? List<String>.from(json['images']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'cargoBookingId': cargoBookingId,
      'cargoCode': cargoCode,
      'tripId': tripId,
      'routeName': routeName,
      'departureTime': departureTime?.toIso8601String(),
      'senderName': senderName,
      'senderPhone': senderPhone,
      'receiverName': receiverName,
      'receiverPhone': receiverPhone,
      'cargoType': cargoType,
      'cargoTypeDisplay': cargoTypeDisplay,
      'weight': weight,
      'pickupLocationName': pickupLocationName,
      'dropoffLocationName': dropoffLocationName,
      'status': status,
      'statusDisplay': statusDisplay,
      'totalAmount': totalAmount,
      'createdAt': createdAt?.toIso8601String(),
      'deliveredAt': deliveredAt?.toIso8601String(),
      'images': images,
    };
  }
}
