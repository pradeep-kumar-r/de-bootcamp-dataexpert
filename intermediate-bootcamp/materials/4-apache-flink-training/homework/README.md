# Homework

- Create a Flink job that sessionizes the input data by IP address and host
- Use a 5 minute gap
- Answer these questions
  - What is the average number of web events of a session from a user on Tech Creator?
  - Compare results between different hosts (zachwilson.techcreator.io, zachwilson.tech, lulu.techcreator.io)



step 1 : remove all current docker images 
	docker compose down --remove-orphans

step 2 : run the docker 
	docker compose exec jobmanager ./bin/flink run -py /opt/src/job/aggregation_job_tes.py --pyFiles /opt/src -d

step 3 : use avg_session_events.sql file to get answer to 
  - What is the average number of web events of a session from a user on Tech Creator?
  - Compare results between different hosts (zachwilson.techcreator.io, zachwilson.tech, lulu.techcreator.io)


  if the the job is sucessfull records will be pupulated to  processed_events
  
  please run 
  select * from processed_events limit 10 

  to verify 


  Note : there will be a delay of 5 mins in for the output to be populated since the gap is 5 mims