@AbapCatalog.viewEnhancementCategory: [ #NONE ]
@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Run Name Value Help'
@ObjectModel.resultSet.sizeCategory: #XS

define view entity ZC_PRC_RunAppNameVH
  as select from zprc_run
{
  key app_name as ApplicationName,

      // From the class of the newest run with this name; no filter or sorting by it
      @EndUserText.label: 'Run Name Text'
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_PRC_NAME_TEXT'
      cast( '' as abap.char(60) ) as ApplicationNameText
} group by app_name
