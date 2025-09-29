select sum(num_hits) / count(*) as avg from processed_events
where host in ('zachwilson.techcreator.io', 'zachwilson.tech', 'lulu.techcreator.io');



select host, sum(num_hits) / count(*) as avg  from processed_events
where host in ('zachwilson.techcreator.io', 'zachwilson.tech', 'lulu.techcreator.io')
group by host;


select * from processed_events;