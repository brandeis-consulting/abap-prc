@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Header Messages of All Steps'
@Metadata.allowExtensions: true
@ObjectModel.usageType: { serviceQuality: #C, sizeCategory: #XL, dataClass: #TRANSACTIONAL }

// One row per step and message of the message app: every error of the step and its
// header of any type. A message that a step has twice counts once.
// Flagged if the step is the latest one of its object. The message app groups over all
// steps, so a group does not vanish when its last object is resumed (the event side
// effect re-reads the group).
// Objects of a simulation run are shown with their run only: they cannot be resumed.
define view entity ZI_PRC_HeaderMessage
  as select from ZI_PRC_ProcessedMessage as Message
    inner join   ZI_PRC_ProcessedObject  as ProcessedObject on ProcessedObject.UUID = Message.ProcessedObjectUUID
{
  key Message.ProcessedStepUUID as StepUUID,
  key Message.MessageClass,
  key Message.MessageNumber,
  key Message.MessageSeverity,
  key Message.MessageVariable1,
  key Message.MessageVariable2,
  key Message.MessageVariable3,
  key Message.MessageVariable4,
  key Message.MessageText,

      ProcessedObject.UUID      as ProcessedObjectUUID,
      ProcessedObject.ProcessName,
      Message.MessageSeverityCode,

      // 1 = message of the latest step, i.e. a current message of the object
      max( cast( case when Message.ProcessedStepUUID = ProcessedObject.LatestStepUUID
                      then 1 else 0 end as abap.int4 ) ) as IsLatestStep,

      // 1 = current message of an object that is not finished, so it can be resumed
      max( cast( case when Message.ProcessedStepUUID = ProcessedObject.LatestStepUUID
                       and ProcessedObject.State <> 'FINISHED'
                      then 1 else 0 end as abap.int4 ) ) as IsResumable
}
where
  (
       Message.IsHeader        = 'X'
    or Message.MessageSeverity = 'E'
  )
  and (
       ProcessedObject.Simulation is null
    or ProcessedObject.Simulation = ''
  )
group by
  Message.ProcessedStepUUID,
  Message.MessageClass,
  Message.MessageNumber,
  Message.MessageSeverity,
  Message.MessageVariable1,
  Message.MessageVariable2,
  Message.MessageVariable3,
  Message.MessageVariable4,
  Message.MessageText,
  ProcessedObject.UUID,
  ProcessedObject.ProcessName,
  Message.MessageSeverityCode
