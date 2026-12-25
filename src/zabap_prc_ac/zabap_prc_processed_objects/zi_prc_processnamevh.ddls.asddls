@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Available Process Names'
@Search.searchable: true
// Reads the table directly: a view on ZI_/ZR_PRC_ProcessedObject inherits the
// value help annotation of ProcessName and would point to itself (dump in the app).
define view entity ZI_PRC_ProcessNameVH
  as select distinct from zprc_proc_object
{
      @Search.defaultSearchElement: true
      @Search.fuzzinessThreshold: 0.6
  key process_name as ProcessName,

      // From the class of the newest object with this process name; no filter or sorting by it
      @EndUserText.label: 'Process Text'
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_PRC_NAME_TEXT'
      cast( '' as abap.char(60) ) as ProcessNameText
}
