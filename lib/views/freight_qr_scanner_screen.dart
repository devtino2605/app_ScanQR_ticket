// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:readhoadon/services/api_service.dart';

class FreightQrScannerScreen extends StatefulWidget {
  final int tripId;

  FreightQrScannerScreen(this.tripId);

  @override
  _FreightQrScannerScreenState createState() => _FreightQrScannerScreenState();
}

class _FreightQrScannerScreenState extends State<FreightQrScannerScreen> {
  MobileScannerController cameraController = MobileScannerController();
  String errorMessage = '';
  String successMessage = '';
  bool isScanning = true;
  
  // State for receiver verification
  Map<String, bool> receiverVerifiedMap = {}; // Track verified status per cargoCode

  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (isScanning && capture.barcodes.isNotEmpty) {
      final barcode = capture.barcodes.first;
      final String? code = barcode.rawValue;
      
      if (code != null) {
        setState(() {
          isScanning = false;
        });
        cameraController.stop();
        
        // Check if this is a receiver QR (JWT token format) or cargo QR
        if (_isReceiverQrToken(code)) {
          _handleReceiverQr(code);
        } else {
          _validateFreightQrCode(code);
        }
      }
    }
  }

  bool _isReceiverQrToken(String qrCode) {
    // JWT token starts with "eyJ" (base64 encoded {"alg":...})
    // Or check if it contains typical JWT structure (3 parts separated by dots)
    return qrCode.startsWith('eyJ') || 
           (qrCode.split('.').length == 3 && qrCode.length > 100);
  }

  Future<void> _handleReceiverQr(String qrToken) async {
    try {
      print('Receiver QR Token detected: ${qrToken.substring(0, 20)}...');
      
      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
              SizedBox(height: 16),
              Text(
                'Đang xác thực người nhận...',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ],
          ),
        ),
      );

      final api = ApiService();
      final response = await api.verifyReceiverQr(qrToken);

      Navigator.of(context).pop(); // Close loading

      if (response['code'] == 200 && response['result']?['success'] == true) {
        final result = response['result'];
        
        setState(() {
          successMessage = result['message'] ?? 'Giao hàng thành công!';
          errorMessage = '';
        });

        // Show success dialog with delivery details
        _showDeliverySuccessDialog(result);
      } else {
        throw Exception(response['message'] ?? 'Xác thực thất bại');
      }
    } catch (e) {
      Navigator.of(context).pop(); // Close loading if exists
      
      setState(() {
        errorMessage = 'Lỗi: $e';
        successMessage = '';
      });
      
      _showResultDialog(false, errorMessage);
    }
  }

  void _showDeliverySuccessDialog(Map<String, dynamic> result) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        child: Container(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Success icon
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle,
                  color: Colors.green[600],
                  size: 64,
                ),
              ),
              SizedBox(height: 20),
              
              // Title
              Text(
                'Giao Hàng Thành Công!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.green[700],
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 16),
              
              // Cargo info
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _buildSuccessInfoRow('Mã hàng', result['cargoCode'] ?? 'N/A'),
                    Divider(height: 20),
                    _buildSuccessInfoRow('Người gửi', result['senderName'] ?? 'N/A'),
                    _buildSuccessInfoRow('SĐT gửi', result['senderPhone'] ?? 'N/A'),
                    Divider(height: 20),
                    _buildSuccessInfoRow('Người nhận', result['receiverName'] ?? 'N/A'),
                    _buildSuccessInfoRow('SĐT nhận', result['receiverPhone'] ?? 'N/A'),
                    if (result['deliveredAt'] != null) ...[
                      Divider(height: 20),
                      _buildSuccessInfoRow('Thời gian', _formatDateTime(result['deliveredAt'])),
                    ],
                  ],
                ),
              ),
              SizedBox(height: 24),
              
              // Close button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop(); // Close success dialog
                    Navigator.of(context).pop(); // Back to list
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[600],
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Hoàn Tất',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _validateFreightQrCode(String qrCode) async {
    try {
      print('Freight QR Code scanned: $qrCode');
      
      // Giải mã QR code để lấy cargoCode
      String cargoCode;
      try {
        // Thử parse JSON nếu QR code là JSON
        final qrData = jsonDecode(qrCode);
        if (qrData is Map<String, dynamic> && qrData.containsKey('cargoCode')) {
          cargoCode = qrData['cargoCode'].toString();
        } else {
          // Nếu không phải JSON, coi như QR code chính là cargoCode
          cargoCode = qrCode;
        }
      } catch (e) {
        // Nếu không parse được JSON, extract từ text hoặc lấy trực tiếp
        // Tìm pattern "CRG-XXXXXXXX-XXXX" trong QR code
        final cargoCodePattern = RegExp(r'CRG-\d{8}-[A-Z0-9]{4}');
        final match = cargoCodePattern.firstMatch(qrCode);
        
        if (match != null) {
          cargoCode = match.group(0)!;
        } else {
          // Nếu không tìm thấy pattern, coi như QR code chính là cargoCode
          cargoCode = qrCode.trim();
        }
      }
      
      print('Extracted cargo code: $cargoCode');
      
      final api = ApiService();
      final response = await api.validateFreightTrip(widget.tripId, cargoCode);
      
      // Kiểm tra response và hiển thị freight info
      if (response['code'] == 200 && response['result'] != null) {
        final result = response['result'];
        
        // Check if cargo is valid
        if (result['isValid'] == true) {
          setState(() {
            successMessage = result['validationMessage'] ?? 'Xác thực hàng hóa thành công!';
            errorMessage = '';
          });
          
          // Hiển thị dialog với thông tin hàng hóa
          _showFreightDialog(result, cargoCode);
        } else {
          throw Exception(result['validationMessage'] ?? 'Hàng hóa không hợp lệ');
        }
      } else {
        throw Exception(response['message'] ?? 'Không tìm thấy hàng hóa hợp lệ');
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Lỗi: $e';
        successMessage = '';
      });
      
      // Hiển thị dialog lỗi
      _showResultDialog(false, errorMessage);
    }
  }

  void _showFreightDialog(Map<String, dynamic> freight, String freightCode) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final currentStatus = freight['status'] ?? 'pending';
            
            return Dialog(
              insetPadding: EdgeInsets.all(16),
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.85,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.orange[400]!, Colors.orange[600]!],
                        ),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(4),
                          topRight: Radius.circular(4),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.inventory_2, color: Colors.white, size: 28),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Thông Tin Hàng Hóa',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.3),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    freightCode,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 13,
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Content
                    Flexible(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Status badge
                            Center(
                              child: Container(
                                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: _getStatusColor(currentStatus).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: _getStatusColor(currentStatus),
                                    width: 2,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _getStatusIcon(currentStatus),
                                      color: _getStatusColor(currentStatus),
                                      size: 20,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      _getStatusText(currentStatus),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: _getStatusColor(currentStatus),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: 20),
                            
                            // Sender Info
                            _buildSectionCard(
                              'Người Gửi',
                              Icons.person_outline,
                              Colors.blue,
                              [
                                _buildInfoRow('Tên', freight['senderName'] ?? 'N/A'),
                                _buildInfoRow('SĐT', freight['senderPhone'] ?? 'N/A'),
                                _buildInfoRow('Điểm lấy', freight['pickupLocationName'] ?? 'N/A'),
                              ],
                            ),
                            SizedBox(height: 12),
                            
                            // Receiver Info
                            _buildSectionCard(
                              'Người Nhận',
                              Icons.person,
                              Colors.green,
                              [
                                _buildInfoRow('Tên', freight['receiverName'] ?? 'N/A'),
                                _buildInfoRow('SĐT', freight['receiverPhone'] ?? 'N/A'),
                                _buildInfoRow('Điểm trả', freight['dropoffLocationName'] ?? 'N/A'),
                              ],
                            ),
                            SizedBox(height: 12),
                            
                            // Freight Details
                            _buildSectionCard(
                              'Thông Tin Hàng',
                              Icons.inventory,
                              Colors.orange,
                              [
                                if (freight['cargoTypeDisplay'] != null)
                                  _buildInfoRow('Loại hàng', freight['cargoTypeDisplay']),
                                _buildInfoRow('Trọng lượng', '${freight['weight'] ?? 0} kg'),
                                if (freight['totalAmount'] != null && freight['totalAmount'] > 0)
                                  _buildInfoRow('Tổng tiền', '${_formatPrice(freight['totalAmount'])} VNĐ'),
                                if (freight['createdAt'] != null)
                                  _buildInfoRow('Ngày tạo', _formatDateTime(freight['createdAt'])),
                                if (freight['deliveredAt'] != null)
                                  _buildInfoRow('Ngày giao', _formatDateTime(freight['deliveredAt'])),
                              ],
                            ),
                            SizedBox(height: 12),
                            
                            // Validation Info Section
                            if (freight['validationMessage'] != null || 
                                freight['isPaid'] != null || 
                                freight['validatedAt'] != null ||
                                freight['description'] != null) ...[
                              _buildSectionCard(
                                'Thông Tin Xác Thực',
                                Icons.verified_outlined,
                                Colors.teal,
                                [
                                  if (freight['isValid'] != null)
                                    _buildInfoRowWithIcon(
                                      'Trạng thái',
                                      freight['isValid'] == true ? 'Hợp lệ' : 'Không hợp lệ',
                                      freight['isValid'] == true ? Icons.check_circle : Icons.cancel,
                                      freight['isValid'] == true ? Colors.green : Colors.red,
                                    ),
                                  if (freight['isPaid'] != null)
                                    _buildInfoRowWithIcon(
                                      'Thanh toán',
                                      freight['isPaid'] == true ? 'Đã thanh toán' : 'Chưa thanh toán',
                                      freight['isPaid'] == true ? Icons.payment : Icons.money_off,
                                      freight['isPaid'] == true ? Colors.green : Colors.orange,
                                    ),
                                  if (freight['validationMessage'] != null)
                                    _buildInfoRow('Thông báo', freight['validationMessage']),
                                  if (freight['validatedAt'] != null)
                                    _buildInfoRow('Thời gian xác thực', _formatDateTime(freight['validatedAt'])),
                                  if (freight['description'] != null && freight['description'].toString().trim().isNotEmpty)
                                    _buildInfoRow('Mô tả', freight['description']),
                                ],
                              ),
                              SizedBox(height: 12),
                            ],
                            
                            // Cargo Images
                            if (freight['images'] != null && (freight['images'] as List).isNotEmpty) ...[
                              Container(
                                padding: EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.grey[50],
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey[300]!),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.photo_library, color: Colors.grey[700], size: 20),
                                        SizedBox(width: 8),
                                        Text(
                                          'Hình Ảnh Hàng Hóa',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 12),
                                    Container(
                                      height: 120,
                                      child: ListView.builder(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: (freight['images'] as List).length,
                                        itemBuilder: (context, index) {
                                          final imageUrl = (freight['images'] as List)[index];
                                          return GestureDetector(
                                            onTap: () {
                                              // Show full image dialog
                                              showDialog(
                                                context: context,
                                                builder: (context) => Dialog(
                                                  child: Column(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Image.network(imageUrl),
                                                      TextButton(
                                                        onPressed: () => Navigator.pop(context),
                                                        child: Text('Đóng'),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            },
                                            child: Container(
                                              margin: EdgeInsets.only(right: 8),
                                              width: 120,
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: Colors.grey[400]!),
                                              ),
                                              child: ClipRRect(
                                                borderRadius: BorderRadius.circular(8),
                                                child: Image.network(
                                                  imageUrl,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (context, error, stackTrace) {
                                                    return Container(
                                                      color: Colors.grey[300],
                                                      child: Column(
                                                        mainAxisAlignment: MainAxisAlignment.center,
                                                        children: [
                                                          Icon(Icons.broken_image, color: Colors.grey[600], size: 32),
                                                          SizedBox(height: 4),
                                                          Text('Lỗi tải ảnh', style: TextStyle(fontSize: 10, color: Colors.grey[600])),
                                                        ],
                                                      ),
                                                    );
                                                  },
                                                  loadingBuilder: (context, child, loadingProgress) {
                                                    if (loadingProgress == null) return child;
                                                    return Center(
                                                      child: CircularProgressIndicator(
                                                        value: loadingProgress.expectedTotalBytes != null
                                                            ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes!
                                                            : null,
                                                        strokeWidth: 2,
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: 12),
                            ],
                          ],
                        ),
                      ),
                    ),
                    // Actions
                    Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        border: Border(
                          top: BorderSide(color: Colors.grey[300]!),
                        ),
                      ),
                      child: Column(
                        children: [
                          // Action buttons based on status
                          // PENDING/CONFIRMED -> PICKED_UP (Xác nhận nhận hàng từ bến)
                          if (currentStatus == 'PENDING' || currentStatus == 'CONFIRMED')
                            Container(
                              width: double.infinity,
                              margin: EdgeInsets.only(bottom: 8),
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  await _updateFreightStatus(freightCode, 'PICKED_UP', 'Xác nhận nhận hàng', setDialogState);
                                },
                                icon: Icon(Icons.check_circle, size: 20),
                                label: Text('Xác Nhận Nhận Hàng', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue[600],
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          
                          // IN_TRANSIT -> ARRIVED (Khi đến điểm đích)
                          if (currentStatus == 'IN_TRANSIT' || currentStatus == 'PICKED_UP')
                            Container(
                              width: double.infinity,
                              margin: EdgeInsets.only(bottom: 8),
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  await _updateFreightStatus(freightCode, 'ARRIVED', 'Đã đến điểm giao hàng', setDialogState);
                                },
                                icon: Icon(Icons.location_on, size: 20),
                                label: Text('Xác Nhận Đã Đến Nơi', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.teal[600],
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          
                          // ARRIVED -> DELIVERED (Giao hàng thành công)
                          if (currentStatus == 'ARRIVED') ...[
                            // Nút quét QR người nhận
                            if (receiverVerifiedMap[freightCode] != true)
                              Container(
                                width: double.infinity,
                                margin: EdgeInsets.only(bottom: 8),
                                child: ElevatedButton.icon(
                                  onPressed: () async {
                                    await _scanReceiverQr(freightCode, setDialogState);
                                  },
                                  icon: Icon(Icons.qr_code_scanner, size: 20),
                                  label: Text('Quét QR Người Nhận', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.indigo[600],
                                    foregroundColor: Colors.white,
                                    padding: EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                            
                            // Hiển thị trạng thái đã xác thực
                            if (receiverVerifiedMap[freightCode] == true)
                              Container(
                                width: double.infinity,
                                margin: EdgeInsets.only(bottom: 8),
                                padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                                decoration: BoxDecoration(
                                  color: Colors.green[50],
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.green[300]!),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.verified_user, color: Colors.green[700], size: 22),
                                    SizedBox(width: 8),
                                    Text(
                                      'Đã xác thực người nhận',
                                      style: TextStyle(
                                        color: Colors.green[700],
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            
                            // Nút giao hàng (chỉ enable sau khi verify)
                            Container(
                              width: double.infinity,
                              margin: EdgeInsets.only(bottom: 8),
                              child: ElevatedButton.icon(
                                onPressed: receiverVerifiedMap[freightCode] == true
                                    ? () async {
                                        await _updateFreightStatus(freightCode, 'DELIVERED', 'Giao hàng thành công cho người nhận', setDialogState);
                                      }
                                    : null,
                                icon: Icon(Icons.done_all, size: 20),
                                label: Text('Xác Nhận Đã Giao Hàng', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: receiverVerifiedMap[freightCode] == true ? Colors.green[600] : Colors.grey,
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          
                          // Return button for DELIVERED/ARRIVED status (if delivery failed)
                          if (currentStatus == 'DELIVERED' || currentStatus == 'ARRIVED')
                            Container(
                              width: double.infinity,
                              margin: EdgeInsets.only(bottom: 12),
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final confirmed = await _showConfirmDialog(context, 'Hoàn Trả Hàng', 'Bạn có chắc chắn muốn hoàn trả hàng về người gửi?');
                                  if (confirmed == true) {
                                    final reason = await _showReasonDialog(context, 'Lý Do Hoàn Trả');
                                    if (reason != null && reason.isNotEmpty) {
                                      await _updateFreightStatus(freightCode, 'RETURNED', reason, setDialogState);
                                    }
                                  }
                                },
                                icon: Icon(Icons.keyboard_return, size: 18),
                                label: Text('Hoàn Trả Hàng', style: TextStyle(fontSize: 14)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.amber[700],
                                  side: BorderSide(color: Colors.amber[300]!),
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () {
                                  Navigator.of(context).pop(); // Đóng dialog
                                  Navigator.of(context).pop(); // Quay lại danh sách
                                },
                                child: Text('Đóng', style: TextStyle(fontSize: 15)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSectionCard(String title, IconData icon, Color color, List<Widget> children) {
    return Container(
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: color,
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, dynamic value, {int maxLines = 1}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value?.toString() ?? 'N/A',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _updateFreightStatus(String cargoCode, String status, String actionName, StateSetter setDialogState) async {
    try {
      // Hiển thị loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
              SizedBox(height: 16),
              Text(
                'Đang cập nhật...',
                style: TextStyle(color: Colors.white),
              ),
            ],
          ),
        ),
      );

      final api = ApiService();
      final response = await api.updateFreightStatus(
        cargoCode,
        status,
        notes: actionName,
      );

      Navigator.of(context).pop(); // Đóng loading dialog

      if (response['code'] == 200) {
        // Hiển thị thông báo thành công
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'Cập nhật trạng thái thành công!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );

        // Đóng dialog và quay lại để refresh danh sách
        Future.delayed(Duration(seconds: 1), () {
          if (mounted) {
            Navigator.of(context).pop(); // Đóng freight dialog
            Navigator.of(context).pop(); // Quay lại danh sách
          }
        });
      } else {
        throw Exception(response['message'] ?? 'Không thể cập nhật trạng thái');
      }
    } catch (e) {
      Navigator.of(context).pop(); // Đóng loading dialog nếu có

      // Hiển thị lỗi
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi: $e'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _scanReceiverQr(String cargoCode, StateSetter setDialogState) async {
    // Pause freight QR scanner
    cameraController.stop();
    
    // Open new scanner for receiver QR
    final receiverQrToken = await showDialog<String>(
      context: context,
      builder: (context) => _ReceiverQrScannerDialog(),
    );
    
    if (receiverQrToken != null && receiverQrToken.isNotEmpty) {
      try {
        // Show loading
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
                SizedBox(height: 16),
                Text(
                  'Đang xác thực...',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
        );

        final api = ApiService();
        final response = await api.verifyReceiverQr(receiverQrToken);

        Navigator.of(context).pop(); // Close loading

        if (response['code'] == 200 && response['result']?['success'] == true) {
          final result = response['result'];
          
          // Update verified state
          setDialogState(() {
            receiverVerifiedMap[cargoCode] = true;
          });

          // Show success message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.verified_user, color: Colors.white),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      result['message'] ?? 'Xác thực người nhận thành công!',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );
        } else {
          throw Exception(response['message'] ?? 'Xác thực thất bại');
        }
      } catch (e) {
        Navigator.of(context).pop(); // Close loading if exists

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi xác thực: $e'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
    
    // Resume freight QR scanner if needed
    if (mounted && isScanning) {
      cameraController.start();
    }
  }

  Future<String?> _showReasonDialog(BuildContext context, String title) async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: 'Nhập lý do...',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: Text('Xác nhận'),
          ),
        ],
      ),
    );
  }

  Future<bool?> _showConfirmDialog(BuildContext context, String title, String message) async {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Không'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Có', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showResultDialog(bool isSuccess, String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(
                isSuccess ? Icons.check_circle : Icons.error,
                color: isSuccess ? Colors.green : Colors.red,
              ),
              SizedBox(width: 8),
              Text(isSuccess ? 'Thành công' : 'Lỗi'),
            ],
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Đóng dialog
                if (isSuccess) {
                  Navigator.of(context).pop(); // Quay lại danh sách
                } else {
                  _resetScanner(); // Tiếp tục quét
                }
              },
              child: Text(isSuccess ? 'OK' : 'Quét lại'),
            ),
          ],
        );
      },
    );
  }

  void _resetScanner() {
    setState(() {
      isScanning = true;
      errorMessage = '';
      successMessage = '';
    });
    cameraController.start();
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'PENDING':
        return Colors.orange;
      case 'CONFIRMED':
        return Colors.blue;
      case 'PICKED_UP':
        return Colors.indigo;
      case 'IN_TRANSIT':
        return Colors.purple;
      case 'ARRIVED':
        return Colors.teal;
      case 'DELIVERED':
        return Colors.green;
      case 'RETURNED':
        return Colors.amber;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'PENDING':
        return Icons.schedule;
      case 'CONFIRMED':
        return Icons.verified;
      case 'PICKED_UP':
        return Icons.inventory;
      case 'IN_TRANSIT':
        return Icons.local_shipping;
      case 'ARRIVED':
        return Icons.location_on;
      case 'DELIVERED':
        return Icons.check_circle;
      case 'RETURNED':
        return Icons.keyboard_return;
      default:
        return Icons.info;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'PENDING':
        return 'Chờ Xác Nhận';
      case 'CONFIRMED':
        return 'Đã Xác Nhận';
      case 'PICKED_UP':
        return 'Đã Lấy Hàng';
      case 'IN_TRANSIT':
        return 'Đang Vận Chuyển';
      case 'ARRIVED':
        return 'Đã Đến Nơi';
      case 'DELIVERED':
        return 'Đã Giao Hàng';
      case 'RETURNED':
        return 'Hoàn Trả';
      default:
        return status;
    }
  }

  String _formatPrice(double price) {
    return price.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }

  String _formatDateTime(String? isoDateTime) {
    if (isoDateTime == null) return 'N/A';
    try {
      final dateTime = DateTime.parse(isoDateTime);
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return isoDateTime;
    }
  }

  Widget _buildInfoRowWithIcon(String label, String value, IconData icon, Color color) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 110,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Icon(icon, color: color, size: 18),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    value,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Quét QR Hàng Hóa'),
        backgroundColor: Colors.orange[700],
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            flex: 4,
            child: MobileScanner(
              controller: cameraController,
              onDetect: _onDetect,
            ),
          ),
          Expanded(
            flex: 1,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange[800]!, Colors.orange[600]!],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inventory_2, color: Colors.white, size: 32),
                  SizedBox(height: 8),
                  Text(
                    'Chuyến đi ID: ${widget.tripId}',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 12),
                  if (!isScanning)
                    ElevatedButton.icon(
                      onPressed: _resetScanner,
                      icon: Icon(Icons.qr_code_scanner),
                      label: Text('Quét lại'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.orange[700],
                        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
                    ),
                  if (isScanning)
                    Text(
                      'Hướng camera vào mã QR hàng hóa để quét',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                      textAlign: TextAlign.center,
                    ),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }
}

// Dialog riêng để quét QR người nhận
class _ReceiverQrScannerDialog extends StatefulWidget {
  @override
  _ReceiverQrScannerDialogState createState() => _ReceiverQrScannerDialogState();
}

class _ReceiverQrScannerDialogState extends State<_ReceiverQrScannerDialog> {
  MobileScannerController scannerController = MobileScannerController();
  bool isScanning = true;

  @override
  void dispose() {
    scannerController.dispose();
    super.dispose();
  }

  void _onDetectReceiverQr(BarcodeCapture capture) {
    if (isScanning && capture.barcodes.isNotEmpty) {
      final barcode = capture.barcodes.first;
      final String? code = barcode.rawValue;
      
      if (code != null && code.isNotEmpty) {
        setState(() {
          isScanning = false;
        });
        scannerController.stop();
        Navigator.of(context).pop(code); // Return QR token
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        height: 500,
        child: Column(
          children: [
            // Header
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.indigo[600]!, Colors.indigo[800]!],
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.qr_code_scanner, color: Colors.white, size: 28),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Quét QR Người Nhận Hàng',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            // Scanner
            Expanded(
              child: MobileScanner(
                controller: scannerController,
                onDetect: _onDetectReceiverQr,
              ),
            ),
            // Footer
            Container(
              padding: EdgeInsets.all(16),
              color: Colors.indigo[50],
              child: Column(
                children: [
                  Icon(Icons.person_pin_circle, color: Colors.indigo[600], size: 32),
                  SizedBox(height: 8),
                  Text(
                    'Yêu cầu người nhận xuất trình mã QR từ email',
                    style: TextStyle(
                      color: Colors.indigo[700],
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
