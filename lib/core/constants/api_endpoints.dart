/// Exact mirror of Android `ApiEndPoint.java` and payment gateway URLs.
class ApiEndpoints {
  ApiEndpoints._();

  // static const String baseUrl = 'https://api.evmcare.com/EVMCare-0.0.1/';
  static const String baseUrl =
      'https://staging-api.evmcare.com/EVMCare-0.0.1/';

  // Login & Auth
  static const String login = 'api/v1/patient/login/combined';
  static const String logout = 'api/v1/patient/logout?platform=android';
  static const String tokenGenerator = 'api/v1/patient/save/androidtoken';

  // Forget Password
  static const String forgetPassword = 'api/v1/patient/forgotpassword';
  static const String generateOtpForgetPassword =
      'api/v1/patient/otpforforgotpassword';

  // Registration
  static const String generateOtp = 'api/v1/patient/otp';
  static const String registration = 'api/v1/patient/register';

  // Patient Profile
  static const String getProfile = 'api/v1/patient/profile';
  static const String saveProfile = 'api/v1/patient/save/app/basic';
  static const String saveProfileEmergency =
      'api/v1/patient/save/app/emergency';
  static const String changePassword = 'api/v1/patient/changepassword';
  static const String getPatientProfile = 'api/v1/patientDocument/downloadFile';
  static const String getPatientProfileFamily =
      'api/v1/patientDocument/downloadFileByID';
  static const String uploadPatientProfile =
      'api/v1/patientDocument/uploadFile';

  // Dashboard & Instant Consultation Counts
  static const String doctorInstantConsultationCount =
      'api/v1/doctor/count/online/instantconsultation';
  static const String physicianInstantConsultationCount =
      'api/v1/physician/count/online/instantconsultation';
  static const String nursingInstantConsultationCount =
      'api/v1/nursing/count/online/instantconsultation';
  static const String doctorPendingInstantConsultationCount =
      'api/v1/slotsBooking/count/online/pendinginstantconsultation';
  static const String physicianPendingInstantConsultationCount =
      'api/v1/physicianSlotsBooking/count/online/pendinginstantconsultation';
  static const String nursingPendingInstantConsultationCount =
      'api/v1/nursingSlotsBooking/count/online/pendinginstantconsultation';

  // Dashboard
  static const String slotsBookingNext = 'api/v1/slotsBooking/list/next';
  static const String pharmacyPreferred = 'api/v1/pharmacy/preferred';
  static const String membershipPurchased =
      'api/v1/membershipplanpurchased/list/patient/latest';
  static const String dashboardStats = 'api/v1/slotsBooking/dashboard/stats';
  static const String walletListFilter = 'api/v1/wallet/list/filter';

  // Language & Video Call
  static const String chooseLanguage = 'api/v1/patient/save/languagepreference';
  static const String zoomSessionApi =
      'api/v1/slotsBooking/update/zoomdetails/patient';
  static String videoJoinPatient(int slotsBookingId) =>
      'api/v1/video/join/patient?slotsBookingId=$slotsBookingId';
  static String videoEndPatient(String meetingId) =>
      'api/v1/video/end/patient?meetingId=$meetingId';

  // Families
  static const String familyList = 'api/v1/familylinking/list';
  static const String linkFamily = 'api/v1/familylinking/save';
  static const String delinkFamily = 'api/v1/familylinking/delink';
  static const String approveFamily = 'api/v1/familylinking/approve';
  static const String rejectFamily = 'api/v1/familylinking/reject';

  // Wallet
  static const String walletList = 'api/v1/wallet/list/filter';
  static const String walletTransactionsList =
      'api/v1/wallettransaction/list/filter';
  static const String walletTransactionsAdd = 'api/v1/wallettransaction/save';
  static const String walletDetail = 'api/v1/wallet/detail';

  // Laboratory
  static const String laboratoryList = 'api/v1/laboratory/list/filter';
  static const String labTestCategoriesFilteredList =
      'api/v1/labtestcategories/list/patient';
  static const String labTestCategoriesListById =
      'api/v1/labtestcategories/list/forlaboratoryById';
  static const String laboratoryProfilePic =
      'api/v1/laboratoryDocument/downloadFileByID';
  static const String laboratorySlot =
      'api/v1/laboratorySlots/list/filter/available/date';

  // Physician
  static const String physicianList = 'api/v1/physician/list/filter';
  static const String physicianAppointmentSlot =
      'api/v1/physicianSlots/list/filter/available/date';
  static const String physicianProfilePic =
      'api/v1/physicianDocument/downloadFileByID';

  // Nursing
  static const String nursingList = 'api/v1/nursing/list/filter';
  static const String nursingAppointmentSlot =
      'api/v1/nursingSlots/list/filter/available/date';
  static const String nursingProfilePic =
      'api/v1/nursingDocument/downloadFileByID';

  // Imaging Center
  static const String imagineCenterList = 'api/v1/imagingcenter/list/filter';
  static const String imagingTestCategoriesFilteredList =
      'api/v1/imagingtestcategories/list/patient';
  static const String imagingTestCategoriesListById =
      'api/v1/imagingtestcategories/list/forimagingcenterById';
  static const String imagingProfilePic =
      'api/v1/imagingcenterDocument/downloadFileByID';
  static const String imagineCenterSlot =
      'api/v1/imagingcenterSlots/list/filter/available/date';

  // Doctor & Professionals
  static const String doctorList = 'api/v1/doctor/list/filter';
  static const String doctorProfilePic =
      'api/v1/doctorDocument/downloadFileByID';
  static const String specialityProfilePic = 'api/v1/webDocument/viewFile';
  static const String professionalList = 'api/v1/doctor/provider/list/filter';

  // Home Care
  static const String homeCareList = 'api/v1/institutes/list/filter';
  static const String homeCareDetails = 'api/v1/institutes/detail/filter';
  static const String homeCareState = 'api/v1/institutes/institute/stats';
  static const String homeCareSpecialityList =
      'api/v1/institutetypespecialities/list/filter';
  static const String homeCareVisitList =
      'api/v1/institutehomevisits/list/filter';
  static const String homeCarePackageList =
      'api/v1/institutepackages/list/filter';
  static const String homeCareProfilePic =
      'api/v1/instituteDocument/downloadFileByID';
  static const String homeCarePackageProfilePic =
      'api/v1/instituteDocument/downloadFile';
  static const String eventPic = 'api/v1/eventFileDocument/viewFile';
  static const String eventFileDownload =
      'api/v1/eventFileDocument/viewFileById';
  static const String homeCarePackageBooking =
      'api/v1/institutepackagesbookings/save';
  static const String homeCarePackageBookingCancellation =
      'api/v1/institutepackagesbookings/cancellation/request';

  // Home Visit Packages
  static const String homeVisitPackageDetail =
      'api/v1/institutepackages/detail/filter';
  static const String homeVisitPackageList =
      'api/v1/institutepackagesbookings/list/filter';
  static const String homeVisitPackageVisitList =
      'api/v1/institutehomevisit/list/filter';
  static const String homeVisitPackageNoteList =
      'api/v1/institutehomevisitnotes/list/filter';
  static const String homeVisitPackageDocList =
      'api/v1/institutehomevisitdocuments/list/filter';
  static const String homeCareRefundWallet =
      'api/v1/institutepackagesbookings/refund/updatewallet';
  static const String homeCareRefundBank =
      'api/v1/institutepackagesbookings/refund/updatebank';

  // Public Providers (Search Professionals filter)
  static const String publicProviders = 'api/v1/public/providers';
  static const String platformFee = 'api/v1/public/platform-fee';

  // Events & Alerts
  static const String eventList = 'api/v1/events/list/filter';
  static const String eventArchive = 'api/v1/events/archive';
  static const String eventFilesList = 'api/v1/eventFiles/list/filter';
  static const String alertList = 'api/v1/alerts/list/filter';
  static const String alertArchive = 'api/v1/alerts/archive';

  // Pharmacy
  static const String pharmacyList = 'api/v1/pharmacy/list/filter';
  static const String pharmacyProfile =
      'api/v1/pharmacyDocument/downloadFileByID';
  static const String pharmacyByDocId = 'api/v1/pharmacy/profileById';
  static const String pharmacySave = 'api/v1/pharmacypreferences/save';
  static const String pharmacyDelete = 'api/v1/pharmacypreferences/delete';

  // Country-Region-City & Master Lists
  static const String countryList = 'api/v1/country/list/active';
  static const String countryListByCity = 'api/v1/city/list/active/byCountry';
  static const String regionList = 'api/v1/region/list/active/filter';
  static const String cityList = 'api/v1/city/list/active/filter';
  static const String specialityList = 'api/v1/speciality/list';
  static const String instituteSpecialityList =
      'api/v1/institutetypespecialities/list/filter';
  static const String specialityListInstant = 'api/v1/speciality/list/instant';
  static const String reasonList = 'api/v1/reasonstext/list';

  // Book Appointment & Payments
  static const String doctorAppointmentSlot = 'api/v1/slots/list/filter';
  static const String paymentTransactionGenerate =
      'api/v1/paymenttransaction/generate';
  static const String updateStripePayment =
      'api/v1/paymenttransaction/updateStripePayment';
  static const String paymentWebirr =
      'api/v1/paymenttransaction/initiateWeBirrPayment';
  static const String paymentSantim =
      'api/v1/paymenttransaction/initiateSantimPayPayment';
  static const String paymentStripe =
      'api/v1/paymenttransaction/initiateStripePayment';
  static const String telebirrInitiate =
      'api/v1/paymenttransaction/initiateInAppWeBirrPayment';
  static const String slotsBooking = 'api/v1/slotsBooking/save';
  static const String updatePaymentTransactionStatus =
      'api/v1/paymenttransaction/updatePaymentTransactionStatus';

  // Appointment Lists
  static const String appointmentListForLaboratory =
      'api/v1/laboratorySlotsBooking/list/booked/filter/patient';
  static const String appointmentListForImagineCenterSlots =
      'api/v1/imagingCenterSlotsBooking/list/booked/filter/patient';
  static const String appointmentListForPhysician =
      'api/v1/physicianSlotsBooking/list/booked/filter/patient';
  static const String appointmentListForNursing =
      'api/v1/nursingSlotsBooking/list/booked/filter/patient';
  static const String appointmentListForAll = 'api/v1/slotsBooking/list/filter';
  static const String slotsBookingListDetails =
      'api/v1/slotsBooking/list/detail';

  // Appointment Cancel / Missed / Accept
  static const String appointmentCancelForAll =
      'api/v1/slotsBooking/cancel/patient';
  static const String appointmentCancelForDoctor =
      'api/v1/doctorSlotsBooking/cancel/patient';
  static const String appointmentCancelForLaboratory =
      'api/v1/laboratorySlotsBooking/cancel/patient';
  static const String appointmentCancelForImagineCenter =
      'api/v1/imagingCenterSlotsBooking/cancel/patient';
  static const String appointmentCancelForPhysician =
      'api/v1/physicianSlotsBooking/cancel/patient';
  static const String appointmentCancelForNursing =
      'api/v1/nursingSlotsBooking/cancel/patient';
  static const String appointmentMissedForDoctor =
      'api/v1/slotsBooking/missed/markedbypatient';
  static const String appointmentAcceptForDoctor =
      'api/v1/slotsBooking/missed/accept/patient';
  static const String appointmentAcceptForPhysician =
      'api/v1/physicianSlotsBooking/missed/accept/patient';
  static const String appointmentAcceptForNursing =
      'api/v1/nursingSlotsBooking/missed/accept/patient';

  // Bank & Refund
  static const String bankList = 'api/v1/patientBankDetails/list/filter';
  static const String bankDetailsSave = 'api/v1/patientBankDetails/save';
  static const String updateBank = 'api/v1/slotsBooking/cancel/updatebank';
  static const String refundToWallet =
      'api/v1/slotsBooking/cancel/updatewallet';
  static const String updateBankPhysician =
      'api/v1/physicianSlotsBooking/cancel/updatebank';
  static const String updateBankNursing =
      'api/v1/nursingSlotsBooking/cancel/updatebank';
  static const String updateBankLab =
      'api/v1/laboratorySlotsBooking/cancel/updatebank';
  static const String updateBankImaging =
      'api/v1/imagingCenterSlotsBooking/cancel/updatebank';

  // Medical History
  static const String getMedicalHistory = 'api/v1/medicalhistory/list/filter';
  static const String getMedicalCategory = 'api/v1/medicalcategories/list';
  static const String saveMedicalHistory =
      'api/v1/MedicalHistoryAccess/save/list';
  static const String saveMedicalHistoryWithoutAccess =
      'api/v1/medicalhistory/save';

  // Membership Plan
  static const String getMembershipPlanList = 'api/v1/membershipplan/list';
  static const String membershipBooking = 'api/v1/membershipplanpurchased/save';
  static const String getMembershipPlanLabTestList =
      'api/v1/membershipplanlabtests/list';
  static const String getMembershipPlanImagingTestList =
      'api/v1/membershipplanimagingtests/list';

  // Purchased Membership Plan
  static const String getPurchasedMembershipPlan =
      'api/v1/membershipplanpurchased/list/patient';
  static const String getPurchasedMembershipPlanLab =
      'api/v1/membershipplanpurchasedlabtests/list';
  static const String getPurchasedMembershipPlanImaging =
      'api/v1/membershipplanpurchasedimagingtests/list';

  // Wellness Center
  static const String getWellnessCenterList =
      'api/v1/wellnesscentercategories/list';
  static const String wellnessCenterQuestionsList =
      'api/v1/wellnesscenterquestions/list/filter';
  static const String wellnessCenterQuestionsDiscussionList =
      'api/v1/wellnesscenterquestiondiscussions/list/filter';
  static const String wellnessCenterQuestionsDiscussionSave =
      'api/v1/wellnesscenterquestiondiscussions/save';
  static const String wellnessCenterQuestionsSave =
      'api/v1/wellnesscenterquestions/save';

  // Support Ticket
  static const String supportTicketList = 'api/v1/supporttickets/list/filter';
  static const String supportTicketSave = 'api/v1/supporttickets/save';
  static const String supportTicketDiscussionList =
      'api/v1/supportticketdiscussions/list/filter';
  static const String supportTicketDiscussionSave =
      'api/v1/supportticketdiscussions/save';

  // Laboratory & Imaging Reports
  static const String getLaboratoryReports =
      'api/v1/laboratoryReports/list/filter';
  static const String getImagineCenterReports =
      'api/v1/imagingcenterReports/list/filter';

  // Diagnosis / Pharmacy Cancel / Prescriptions / Appointment Details
  static const String getDiagnosisPrescription =
      'api/v1/doctorAppointment/filter/ByDoctorSlotBookingId';
  static const String cancelDoctorAppointmentPharmacy =
      'api/v1/appointments/pharmacystore/cancel';
  static const String getDiagnosisPrescriptionPhysician =
      'api/v1/physicianAppointment/filter/ByPhysicianSlotBookingId';
  static const String cancelPhysicianAppointmentPharmacy =
      'api/v1/physicianAppointment/pharmacystore/cancel';
  static const String getDiagnosisPrescriptionNursing =
      'api/v1/nursingAppointment/filter/ByNursingSlotBookingId';
  static const String cancelNursingAppointmentPharmacy =
      'api/v1/nursingAppointment/pharmacystore/cancel';
  static const String downloadPrescription =
      'api/v1/appointments/downloadPrescription';
  static const String getAppointmentDetail =
      'api/v1/appointments/filter/detail';
  static const String getAppointmentLabPrescriptionList =
      'api/v1/appointmentlaboratoryprescription/filter/list';
  static const String getAppointmentImagingPrescriptionList =
      'api/v1/appointmentimagingcenterprescription/filter/list';

  // Redirect URL prefix from WebView payment
  static const String paymentRedirectPrefix =
      'https://evmcare.com/patient.html#/bookingstatus';
  static const String legacyPaymentRedirectPrefix =
      'https://evm.techregnum.com/patient.html#/bookingstatus';
}
