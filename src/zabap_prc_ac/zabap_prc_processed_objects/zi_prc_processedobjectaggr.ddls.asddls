@AccessControl.authorizationCheck: #CHECK

@EndUserText.label: 'Process Object Aggregates'

define view entity ZI_PRC_ProcessedObjectAggr
  as select from ZR_PRC_ProcessedStep

  // Process name for the access control
  association [1..1] to ZI_PRC_ProcessedObject as _ProcessedObject on $projection.ProcessedObjectUUID = _ProcessedObject.UUID
{
  key ProcessedObjectUUID,

      count(*)             as StepCounter,

      _ProcessedObject
}

where StartState <> EndState // only count real transitions
group by ProcessedObjectUUID
