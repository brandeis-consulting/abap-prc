@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Run - BO'
@Metadata.allowExtensions: true

define root view entity ZR_PRC_RunTP
  as select from ZI_PRC_Run

  composition [0..*] of ZR_PRC_RunParameterTP    as _Parameter
  // For 2023 only, where the app does not evaluate the severity filter of the lists: the filter is
  // in the ON condition. 2025 has its own version of this view in ZABAP_PRC_RUN_APP_2025; keep
  // everything else the same. An object without a step has no severity and is in neither list,
  // like in the counters of ZR_PRC_RunProgress.
  association [0..*] to ZR_PRC_ProcessedObjectTP as _ProcessedObjectsErrors  on  $projection.UUID = _ProcessedObjectsErrors.RunUUID
                                                                                  and _ProcessedObjectsErrors.MessageSeverity = 'E'
  association [0..*] to ZR_PRC_ProcessedObjectTP as _ProcessedObjectsSuccess on  $projection.UUID = _ProcessedObjectsSuccess.RunUUID
                                                                                  and _ProcessedObjectsSuccess.MessageSeverity <> 'E'
{
  key UUID,

      ApplicationName,
      JobName,
      JobID,
      JobCount,
      JobClassName,
      JobStart,
      JobEnd,
      MessageSeverity,
      CurrentlyProcessedNumber,
      ExecutionStatus,
      Simulation,
      NumberOfSuccess,
      SeverityCodeSuccess,
      NumberOfErrors,
      SeverityCodeError,
      TotalNumber,
      CreatedBy,
      MessageClass,
      MessageNumber,
      MessageVariable1,
      MessageVariable2,
      MessageVariable3,
      MessageVariable4,
      MessageText,

      _Parameter,
      _ExecutionStatusText,
      _ProcessedObjectsErrors,
      _ProcessedObjectsSuccess
}
